// Applications (one per root window), value conversion, callbacks and the event loop.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.Management.Automation;
using System.Runtime.ExceptionServices;
using System.Text;
using System.Threading;

namespace PSTkUI
{
    // Thrown when Tcl/Tk reports an error. Message is the text from Tk, unchanged.
    public sealed class TclException : Exception
    {
        public TclException(string message) : base(message) { }
    }

    // Anything that has a name on the Tcl side (widgets, variables, images, fonts).
    public interface ITclNamed
    {
        string TclName { get; }
    }

    // A command that can be handed to Tk, such as "<widget> yview".
    public sealed class TkCommand
    {
        internal readonly object[] Words;
        internal TkCommand(object[] words) { Words = words; }
    }

    internal enum CallbackKind { Plain, Event, Validate }

    internal sealed class TkCallback
    {
        internal string Name;
        internal ScriptBlock Script;
        internal TkWidget Owner;
        internal CallbackKind Kind;
        internal bool Once;
        internal string Key;
    }

    public sealed class TkApp
    {
        private const string DeletedCommand = "__pstkui_deleted";
        internal const string EventFields = " %# %b %f %h %k %s %t %w %x %y %A %E %K %N %W %T %X %Y %D %d";

        // Tk is independent per thread, so the list of applications is kept per thread too.
        [ThreadStatic] private static List<TkApp> threadApps;

        // Depth of calls into Tcl. An interpreter can only be released safely at 0.
        [ThreadStatic] private static int callDepth;
        // Exception that has to be carried across the stack frames of Tcl (Ctrl+C, exit).
        [ThreadStatic] private static ExceptionDispatchInfo pending;
        [ThreadStatic] private static int loopDepth;

        // Set once when the module is imported.
        private static string moduleRoot;
        private static string runtimeDirectory;
        private static string tclsh;

        private readonly Dictionary<string, TkCallback> callbacks = new Dictionary<string, TkCallback>();
        private readonly Dictionary<string, TkWidget> widgets = new Dictionary<string, TkWidget>();
        private readonly Dictionary<string, string> afterCallbacks = new Dictionary<string, string>();
        private readonly Dictionary<string, int> counters = new Dictionary<string, int>();
        private readonly List<TkWidget> deleted = new List<TkWidget>();
        private readonly List<WeakReference> variables = new List<WeakReference>();
        private readonly int threadId;
        private TclEngine engine;
        private bool rootGone;
        private bool quit;
        private int sequence;

        private static List<TkApp> Live { get { return threadApps ?? (threadApps = new List<TkApp>()); } }

        // Hooks passed in by New-Tk. A script block only runs in the runspace that created it,
        // so they are stored per application instead of being shared in static fields.
        private readonly ScriptBlock pulse;
        private readonly ScriptBlock defaultErrorReporter;

        // The oldest application still alive. Used when Master is omitted.
        public static TkApp Default { get { return Live.Count > 0 ? Live[0] : null; } }

        public TkRoot Root { get; private set; }
        public string PatchLevel { get; private set; }
        public bool IsDestroyed { get { return rootGone || engine == null || !engine.IsAlive; } }
        internal ScriptBlock ErrorReporter { get; set; }

        private TkApp(ScriptBlock pulse, ScriptBlock defaultErrorReporter)
        {
            this.pulse = pulse;
            this.defaultErrorReporter = defaultErrorReporter;
            threadId = Thread.CurrentThread.ManagedThreadId;
        }

        // ---- Creation and teardown --------------------------------------------------

        // With tclsh, Tcl/Tk runs in a separate process. Without it, the libraries in runtimeDirectory are loaded.
        public static void Configure(string moduleRoot, string runtimeDirectory, string tclsh)
        {
            TkApp.moduleRoot = moduleRoot;
            TkApp.runtimeDirectory = String.IsNullOrEmpty(runtimeDirectory) ? null : runtimeDirectory;
            TkApp.tclsh = String.IsNullOrEmpty(tclsh) ? null : tclsh;
        }

        public static TkRoot Create(string applicationName, bool dpiAware, ScriptBlock pulse, ScriptBlock defaultErrorReporter)
        {
            TkApp app = new TkApp(pulse, defaultErrorReporter);
            if (tclsh == null) { app.engine = new NativeEngine(runtimeDirectory, applicationName, dpiAware, app.OnCommand, app.RunPulse); }
            else { app.engine = new ProcessEngine(moduleRoot, runtimeDirectory, tclsh, applicationName, app.OnCommand, app.RunPulse); }
            try { app.Initialize(); }
            catch
            {
                app.CloseEngine();
                throw;
            }
            Live.Add(app);
            return app.Root;
        }

        private void Initialize()
        {
            engine.CreateCommand(DeletedCommand);
            // Tk adds a dashed tear-off entry to menus by default, which looks out of place today.
            Call("option", "add", "*Menu.tearOff", "0", "widgetDefault");
            // Treeview rows are fixed at 20 pixels, which clips text on high-DPI displays. Derive them from the font.
            Eval("foreach t [ttk::style theme names] { ttk::style theme settings $t {" +
                " ttk::style configure Treeview -rowheight [expr {[font metrics TkDefaultFont -linespace] + 4}] } }");
            PatchLevel = Call("info", "patchlevel");
            Root = new TkRoot(this);
            Track(Root);
        }

        public static void DestroyAll()
        {
            foreach (TkApp app in Live.ToArray()) { app.DestroyQuietly(); }
            ReleaseDeadApps();
        }

        private void DestroyQuietly()
        {
            if (IsDestroyed) { return; }
            // Script blocks bound to <Destroy> are interrupted while stopping, but the window is gone by then.
            try { Call("destroy", "."); }
            catch (Exception) { pending = null; }
        }

        // Release applications whose root has been destroyed, once no call into Tcl is in progress.
        private static void ReleaseDeadApps()
        {
            if (callDepth != 0) { return; }
            foreach (TkApp app in Live.ToArray())
            {
                if (!app.IsDestroyed) { continue; }
                // Detach below goes through Call as well, so leave the list first to avoid recursion.
                Live.Remove(app);
                // Keep the last values on the .NET side so they can be read after the window is closed.
                foreach (WeakReference reference in app.variables)
                {
                    TkVariable variable = reference.Target as TkVariable;
                    if (variable != null) { variable.Detach(); }
                }
                app.callbacks.Clear();
                app.widgets.Clear();
                app.CloseEngine();
            }
        }

        private void CloseEngine()
        {
            TclEngine closing = engine;
            engine = null;
            callDepth++;
            try { closing.Close(); }
            finally { callDepth--; }
        }

        private void Check()
        {
            if (engine == null) { throw new InvalidOperationException(Messages.Get("WindowClosed")); }
            if (Thread.CurrentThread.ManagedThreadId != threadId)
            {
                throw new InvalidOperationException(Messages.Get("WrongThread"));
            }
        }

        // ---- Calling Tcl ------------------------------------------------------------

        public string Call(params object[] words)
        {
            return Invoke(words, false)[0];
        }

        // Returns the result as a Tcl list.
        public string[] CallList(params object[] words)
        {
            return Invoke(words, true);
        }

        internal string Call(List<object> words)
        {
            return Invoke(words.ToArray(), false)[0];
        }

        private string[] Invoke(object[] words, bool asList)
        {
            Check();
            CollectDeleted();
            object[] values = new object[words.Length];
            for (int i = 0; i < words.Length; i++) { values[i] = ToTcl(words[i]); }
            try
            {
                string[] result;
                int code;
                callDepth++;
                try { code = engine.Eval(values, asList, out result); }
                catch (TclException)
                {
                    // Tcl is gone. An interruption that is still pending takes precedence.
                    ThrowPending();
                    throw;
                }
                finally { callDepth--; }
                ThrowPending();
                if (code == TclEngine.Error) { throw new TclException(result[0]); }
                return result;
            }
            finally { ReleaseDeadApps(); }
        }

        // Runs a Tcl script as is.
        public string Eval(string script) { return Call("eval", script); }

        // Splits a string in Tcl list format into an array.
        public string[] SplitList(string list) { return CallList("lrange", list, "0", "end"); }

        private static void ThrowPending()
        {
            ExceptionDispatchInfo info = pending;
            if (info == null) { return; }
            // If frames of Tcl remain below us, the outer OnCommand catches this and makes it pending again.
            pending = null;
            info.Throw();
        }

        // ---- .NET values to Tcl values ----------------------------------------------

        internal static object Unwrap(object value)
        {
            PSObject wrapped = value as PSObject;
            return wrapped != null ? wrapped.BaseObject : value;
        }

        // Converts a value to what TclEngine accepts: string, byte[] or object[].
        private object ToTcl(object value)
        {
            object raw = Unwrap(value);
            if (raw == null) { return ""; }
            string text = raw as string;
            if (text != null) { return ToTclString(text); }
            if (raw is bool) { return (bool)raw ? "1" : "0"; }
            ITclNamed named = raw as ITclNamed;
            if (named != null) { return named.TclName; }
            TkCommand command = raw as TkCommand;
            if (command != null) { return ToTclList(command.Words); }
            ScriptBlock script = raw as ScriptBlock;
            if (script != null) { return Register(script, Root, CallbackKind.Plain, null).Name; }
            if (raw is byte[]) { return raw; }
            IDictionary dictionary = raw as IDictionary;
            if (dictionary != null)
            {
                List<object> pairs = new List<object>();
                foreach (DictionaryEntry entry in dictionary) { pairs.Add(entry.Key); pairs.Add(entry.Value); }
                return ToTclList(pairs);
            }
            IEnumerable sequenceValue = raw as IEnumerable;
            if (sequenceValue != null) { return ToTclList(sequenceValue); }
            return ToTclString(LanguagePrimitives.ConvertTo<string>(value));
        }

        // Tk shows CR as a character instead of a line break, so normalize Windows line endings to LF.
        private static string ToTclString(string text)
        {
            return text.IndexOf('\r') >= 0 ? text.Replace("\r\n", "\n") : text;
        }

        private object[] ToTclList(IEnumerable values)
        {
            List<object> items = new List<object>();
            foreach (object item in values) { items.Add(ToTcl(item)); }
            return items.ToArray();
        }

        // ---- Widget tracking --------------------------------------------------------

        internal string NextName(string prefix)
        {
            int number;
            counters.TryGetValue(prefix, out number);
            counters[prefix] = ++number;
            return "!" + prefix + number.ToString(CultureInfo.InvariantCulture);
        }

        internal void Track(TkWidget widget)
        {
            widgets[widget.Path] = widget;
            // Destroying a widget also deletes its command, which is our cue to clean up.
            Call("trace", "add", "command", widget.Path, "delete", DeletedCommand);
        }

        internal void Track(TkVariable variable)
        {
            variables.RemoveAll(delegate(WeakReference reference) { return !reference.IsAlive; });
            variables.Add(new WeakReference(variable));
        }

        internal TkWidget FindWidget(string path)
        {
            if (String.IsNullOrEmpty(path)) { return null; }
            TkWidget widget;
            // Also allow access to widgets that PSTkUI did not create, such as those inside Tk dialogs.
            return widgets.TryGetValue(path, out widget) ? widget : new TkWidget(this, null, path, null);
        }

        private void OnWidgetDeleted(string command)
        {
            string path = command.StartsWith("::", StringComparison.Ordinal) ? command.Substring(2) : command;
            if (path == ".") { rootGone = true; }
            TkWidget widget;
            if (widgets.TryGetValue(path, out widget)) { deleted.Add(widget); }
        }

        // Callbacks are released only after <Destroy> handlers have run.
        private void CollectDeleted()
        {
            if (deleted.Count == 0 || callDepth != 0) { return; }
            foreach (TkWidget widget in deleted)
            {
                TkWidget current;
                // If a widget was recreated under the same name, keep the new registration.
                if (widgets.TryGetValue(widget.Path, out current) && current == widget) { widgets.Remove(widget.Path); }
            }
            foreach (TkCallback callback in new List<TkCallback>(callbacks.Values))
            {
                if (deleted.Contains(callback.Owner)) { Release(callback.Name); }
            }
            deleted.Clear();
        }

        // ---- Callbacks --------------------------------------------------------------

        // Registrations with the same key replace each other. The caller releases the old one on success.
        internal TkCallback Register(ScriptBlock script, TkWidget owner, CallbackKind kind, string key)
        {
            TkCallback callback = new TkCallback();
            callback.Name = "pstkui_cb" + (++sequence).ToString(CultureInfo.InvariantCulture);
            callback.Script = script;
            callback.Owner = owner;
            callback.Kind = kind;
            callback.Key = key;
            callbacks[callback.Name] = callback;
            engine.CreateCommand(callback.Name);
            return callback;
        }

        internal void Release(string name)
        {
            if (engine == null || !callbacks.Remove(name) || !engine.IsAlive) { return; }
            engine.DeleteCommand(name);
        }

        // Releases callbacks registered earlier for the same widget and purpose.
        internal void ReleaseReplaced(TkCallback current)
        {
            foreach (TkCallback callback in new List<TkCallback>(callbacks.Values))
            {
                if (callback != current && callback.Owner == current.Owner && callback.Key == current.Key) { Release(callback.Name); }
            }
        }

        internal void ReleaseCallbacks(TkWidget owner)
        {
            foreach (TkCallback callback in new List<TkCallback>(callbacks.Values))
            {
                if (callback.Owner == owner) { Release(callback.Name); }
            }
        }

        // Number of registered callbacks. Used to check for leaks.
        public int CallbackCount { get { return callbacks.Count; } }

        internal string After(object delay, ScriptBlock script)
        {
            TkCallback callback = Register(script, Root, CallbackKind.Plain, null);
            callback.Once = true;
            string id = Call("after", delay, callback.Name);
            afterCallbacks[id] = callback.Name;
            callback.Key = "after:" + id;
            return id;
        }

        internal void AfterCancel(string id)
        {
            Call("after", "cancel", id);
            string name;
            if (!afterCallbacks.TryGetValue(id, out name)) { return; }
            afterCallbacks.Remove(id);
            Release(name);
        }

        private int OnCommand(string[] words, out object result)
        {
            result = null;
            // An exception must not reach the frames of Tcl, so catch everything.
            try
            {
                if (words[0] == DeletedCommand)
                {
                    OnWidgetDeleted(words[1]);
                    return TclEngine.Ok;
                }
                TkCallback callback;
                if (pending != null || !callbacks.TryGetValue(words[0], out callback)) { return TclEngine.Ok; }
                try { return Run(callback, words, out result); }
                finally
                {
                    if (callback.Once)
                    {
                        afterCallbacks.Remove(callback.Key.Substring("after:".Length));
                        Release(callback.Name);
                    }
                }
            }
            catch (Exception ex)
            {
                pending = ExceptionDispatchInfo.Capture(ex);
                return TclEngine.Ok;
            }
        }

        private int Run(TkCallback callback, string[] words, out object result)
        {
            result = null;
            object output = null;
            try
            {
                object[] arguments;
                TkWidget self = callback.Owner;
                if (callback.Kind == CallbackKind.Event)
                {
                    TkEvent e = new TkEvent(this, words);
                    self = e.Widget ?? self;
                    arguments = new object[] { e };
                }
                else if (callback.Kind == CallbackKind.Validate)
                {
                    arguments = new object[] { new TkValidation(this, words) };
                }
                else
                {
                    arguments = new object[words.Length - 1];
                    Array.Copy(words, 1, arguments, 0, arguments.Length);
                }
                output = InvokeScript(callback.Script, self, arguments);
            }
            catch (Exception ex)
            {
                Exception flow = FindFlowException(ex);
                if (flow is BreakException) { return callback.Kind == CallbackKind.Event ? TclEngine.Break : TclEngine.Ok; }
                if (flow is ContinueException) { return TclEngine.Ok; }
                if (flow != null) { ExceptionDispatchInfo.Capture(flow).Throw(); }
                ReportError(ex);
            }

            if (IsDestroyed) { return TclEngine.Ok; }
            if (callback.Kind == CallbackKind.Validate)
            {
                // Do not block input when the script returned nothing or failed.
                result = output == null || LanguagePrimitives.IsTrue(output) ? "1" : "0";
                return TclEngine.Ok;
            }
            if (callback.Kind == CallbackKind.Event)
            {
                return "break".Equals(Unwrap(output)) ? TclEngine.Break : TclEngine.Ok;
            }
            result = ToTcl(output);
            return TclEngine.Ok;
        }

        // Runs a script block with $_ (first argument) and $this (widget) set, and returns its last output.
        internal static object InvokeScript(ScriptBlock script, object self, object[] arguments)
        {
            List<PSVariable> variables = new List<PSVariable>();
            variables.Add(new PSVariable("_", arguments.Length > 0 ? arguments[0] : null));
            variables.Add(new PSVariable("this", self));
            ICollection<PSObject> output = script.InvokeWithContext((Dictionary<string, ScriptBlock>)null, variables, arguments);
            object last = null;
            foreach (PSObject item in output) { last = item; }
            return last;
        }

        // Finds exceptions that represent control flow rather than errors: Ctrl+C, exit, break and so on.
        private static Exception FindFlowException(Exception ex)
        {
            for (Exception e = ex; e != null; e = e.InnerException)
            {
                if (e is PipelineStoppedException || e is FlowControlException) { return e; }
            }
            return null;
        }

        private void ReportError(Exception ex)
        {
            RuntimeException runtime = ex as RuntimeException;
            ErrorRecord record = runtime != null && runtime.ErrorRecord != null
                ? new ErrorRecord(runtime.ErrorRecord, ex)
                : new ErrorRecord(ex, "PSTkUI.CallbackError", ErrorCategory.NotSpecified, null);
            ScriptBlock reporter = ErrorReporter ?? defaultErrorReporter;
            if (reporter == null) { return; }
            try { InvokeScript(reporter, Root, new object[] { record }); }
            catch (Exception inner)
            {
                Exception flow = FindFlowException(inner);
                if (flow != null) { ExceptionDispatchInfo.Capture(flow).Throw(); }
                // A failure in the reporter itself must not stop the application.
            }
        }

        // ---- Event loop -------------------------------------------------------------

        internal void MainLoop()
        {
            Check();
            quit = false;
            RunLoop(delegate { return quit; });
            quit = false;
        }

        internal void Quit() { quit = true; }

        internal void RunLoop(Func<bool> finished)
        {
            Check();
            loopDepth++;
            TclEngine running = engine;
            if (loopDepth == 1) { running.StartPulse(); }
            try
            {
                while (!IsDestroyed && !finished())
                {
                    CollectDeleted();
                    callDepth++;
                    try { engine.DoOneEvent(); }
                    catch (TclException)
                    {
                        ThrowPending();
                        throw;
                    }
                    finally { callDepth--; }
                    ThrowPending();
                }
            }
            catch
            {
                // Interrupted by Ctrl+C or exit. Close the window instead of leaving it unresponsive.
                if (callDepth == 0) { DestroyQuietly(); }
                throw;
            }
            finally
            {
                loopDepth--;
                if (loopDepth == 0) { running.StopPulse(); }
                ReleaseDeadApps();
            }
        }

        // Called every 100 ms so that Ctrl+C and Register-ObjectEvent keep working.
        // Returns false when the script is being stopped.
        private bool RunPulse()
        {
            if (pending != null) { return false; }
            try
            {
                if (pulse != null) { pulse.Invoke(); }
                return true;
            }
            catch (Exception ex)
            {
                pending = ExceptionDispatchInfo.Capture(FindFlowException(ex) ?? ex);
                return false;
            }
        }
    }
}
