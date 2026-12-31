// Operations shared by all widgets. Method names are tkinter's snake_case names in PascalCase.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Collections.Specialized;
using System.Globalization;
using System.Management.Automation;
using System.Text.RegularExpressions;

namespace PSTkUI
{
    public class TkWidget : ITclNamed
    {
        public string Path { get; private set; }
        public string TclType { get; private set; }
        public TkWidget Master { get; private set; }
        public TkApp App { get; private set; }
        string ITclNamed.TclName { get { return Path; } }

        internal TkWidget(TkApp app, TkWidget master, string path, string tclType)
        {
            App = app;
            Master = master;
            Path = path;
            TclType = tclType;
        }

        public override string ToString() { return Path; }

        // ---- Creation ---------------------------------------------------------------

        // type is a Tcl command name such as "button" or "ttk::button".
        public static TkWidget Create(TkWidget master, string type, string name, IDictionary options)
        {
            TkApp app = master.App;
            if (String.IsNullOrEmpty(name)) { name = app.NextName(type.Replace("::", "")); }
            else if (name.IndexOf('.') >= 0) { throw new ArgumentException(Messages.Get("InvalidWidgetName", name)); }
            string path = (master.Path == "." ? "" : master.Path) + "." + name;
            TkWidget widget = Construct(app, master, path, type);
            List<object> words = new List<object>(new object[] { type, path });
            try
            {
                widget.AppendOptions(words, options, true);
                app.Call(words);
            }
            catch
            {
                app.ReleaseCallbacks(widget);
                throw;
            }
            app.Track(widget);
            return widget;
        }

        private static TkWidget Construct(TkApp app, TkWidget master, string path, string type)
        {
            switch (type)
            {
                case "toplevel": return new TkToplevel(app, master, path, type);
                case "button": case "checkbutton": case "radiobutton":
                case "ttk::button": case "ttk::checkbutton": case "ttk::radiobutton":
                    return new TkButton(app, master, path, type);
                case "entry": case "ttk::entry": return new TkEntry(app, master, path, type);
                case "spinbox": case "ttk::spinbox": return new TkSpinbox(app, master, path, type);
                case "ttk::combobox": return new TtkCombobox(app, master, path, type);
                case "text": return new TkText(app, master, path, type);
                case "listbox": return new TkListbox(app, master, path, type);
                case "canvas": return new TkCanvas(app, master, path, type);
                case "menu": return new TkMenu(app, master, path, type);
                case "scale": case "ttk::scale": return new TkScale(app, master, path, type);
                case "scrollbar": case "ttk::scrollbar": return new TkScrollbar(app, master, path, type);
                case "panedwindow": case "ttk::panedwindow": return new TkPanedWindow(app, master, path, type);
                case "ttk::notebook": return new TtkNotebook(app, master, path, type);
                case "ttk::progressbar": return new TtkProgressbar(app, master, path, type);
                case "ttk::treeview": return new TtkTreeview(app, master, path, type);
                default: return new TkWidget(app, master, path, type);
            }
        }

        // ---- Internal helpers -------------------------------------------------------

        // Accepts "-Text", "text" and "Text" alike. All Tk option names are lowercase.
        internal static string OptionName(object key)
        {
            return LanguagePrimitives.ConvertTo<string>(key).TrimStart('-').ToLowerInvariant();
        }

        // keyed: true for options of the widget itself. Setting the same option again releases the old callback.
        internal List<TkCallback> AppendOptions(List<object> words, IDictionary options, bool keyed)
        {
            List<TkCallback> registered = new List<TkCallback>();
            if (options == null) { return registered; }
            foreach (DictionaryEntry entry in options)
            {
                string name = OptionName(entry.Key);
                object value = entry.Value;
                ScriptBlock script = TkApp.Unwrap(value) as ScriptBlock;
                if (script != null)
                {
                    bool validate = name == "validatecommand" || name == "invalidcommand" || name == "vcmd" || name == "invcmd";
                    TkCallback callback = App.Register(script, this, validate ? CallbackKind.Validate : CallbackKind.Plain, keyed ? "option:" + name : null);
                    if (keyed) { registered.Add(callback); }
                    value = callback.Name;
                    if (validate)
                    {
                        List<object> command = new List<object>();
                        command.Add(callback.Name);
                        command.AddRange(TkValidation.Fields);
                        value = command;
                    }
                }
                words.Add("-" + name);
                words.Add(value);
            }
            return registered;
        }

        // Runs "<path> subcommand ...". A trailing hashtable is expanded into options.
        internal string Do(params object[] words) { return App.Call(Compose(words)); }
        internal string[] DoList(params object[] words) { return App.CallList(Compose(words).ToArray()); }
        internal int DoInt(params object[] words) { return TclValue.ToInt(App.Call(Compose(words))); }
        internal bool DoBool(params object[] words) { return TclValue.ToBool(App.Call(Compose(words))); }

        private List<object> Compose(object[] words)
        {
            List<object> result = new List<object>();
            result.Add(Path);
            for (int i = 0; i < words.Length; i++)
            {
                IDictionary options = TkApp.Unwrap(words[i]) as IDictionary;
                if (options != null && i == words.Length - 1) { AppendOptions(result, options, false); }
                else { result.Add(words[i]); }
            }
            return result;
        }

        private string CallWithOptions(object[] words, IDictionary options)
        {
            List<object> list = new List<object>(words);
            AppendOptions(list, options, false);
            return App.Call(list);
        }

        // Flattens arguments passed as arrays, to allow calls like $canvas.CreateLine($points).
        internal static List<object> Flatten(object[] values)
        {
            List<object> result = new List<object>();
            if (values == null) { return result; }
            foreach (object value in values)
            {
                object raw = TkApp.Unwrap(value);
                object[] array = raw as object[];
                if (array != null) { result.AddRange(Flatten(array)); }
                else if (raw is IEnumerable && !(raw is string) && !(raw is IDictionary))
                {
                    foreach (object item in (IEnumerable)raw) { result.Add(item); }
                }
                else { result.Add(value); }
            }
            return result;
        }

        // Converts an array of "-key value ..." into a dictionary.
        internal static OrderedDictionary ToDictionary(string[] pairs)
        {
            OrderedDictionary result = new OrderedDictionary(StringComparer.OrdinalIgnoreCase);
            for (int i = 0; i + 1 < pairs.Length; i += 2) { result[pairs[i].TrimStart('-')] = pairs[i + 1]; }
            return result;
        }

        // Converts the result of configure, a list of {name dbName dbClass default current}, into a dictionary.
        internal OrderedDictionary ToOptionDictionary(string[] entries)
        {
            OrderedDictionary result = new OrderedDictionary(StringComparer.OrdinalIgnoreCase);
            foreach (string entry in entries)
            {
                string[] parts = App.SplitList(entry);
                if (parts.Length == 5) { result[parts[0].TrimStart('-')] = parts[4]; }
            }
            return result;
        }

        // ---- Configuration ----------------------------------------------------------

        // Allows reading and writing options as $label['text'] = '...'.
        // With the default name Item, PowerShell could not call the Item() method of Treeview.
        [System.Runtime.CompilerServices.IndexerName("Option")]
        public object this[string option]
        {
            get { return Cget(option); }
            set
            {
                OrderedDictionary options = new OrderedDictionary();
                options[option] = value;
                Configure(options);
            }
        }

        public string Cget(string option) { return Do("cget", "-" + OptionName(option)); }

        public void Configure(IDictionary options)
        {
            List<object> words = new List<object>(new object[] { Path, "configure" });
            List<TkCallback> registered = AppendOptions(words, options, true);
            try { App.Call(words); }
            catch
            {
                foreach (TkCallback callback in registered) { App.Release(callback.Name); }
                throw;
            }
            foreach (TkCallback callback in registered) { App.ReleaseReplaced(callback); }
        }

        // Returns all options with their current values.
        public OrderedDictionary Configure() { return ToOptionDictionary(DoList("configure")); }

        // Calls any subcommand directly. An escape hatch for features without a dedicated method.
        public string Call(params object[] arguments) { return Do(arguments); }

        // Creates a command that can be given to options of other widgets, such as -YScrollCommand.
        public TkCommand Command(params object[] arguments)
        {
            object[] words = new object[arguments.Length + 1];
            words[0] = Path;
            Array.Copy(arguments, 0, words, 1, arguments.Length);
            return new TkCommand(words);
        }

        public string[] SplitList(string list) { return App.SplitList(list); }

        // Changes the state of a ttk widget, e.g. State('disabled') or State('!disabled').
        public virtual string[] State(params string[] specification)
        {
            return specification == null || specification.Length == 0 ? DoList("state") : DoList("state", specification);
        }

        public bool InState(params string[] specification) { return DoBool("instate", specification); }

        // ---- Geometry ---------------------------------------------------------------

        public void Pack() { Pack(null); }
        public void Pack(IDictionary options) { CallWithOptions(new object[] { "pack", "configure", Path }, options); }
        public void PackForget() { App.Call("pack", "forget", Path); }
        public OrderedDictionary PackInfo() { return ToDictionary(App.CallList("pack", "info", Path)); }
        public void PackPropagate(bool enabled) { App.Call("pack", "propagate", Path, enabled); }

        public void Grid() { Grid(null); }
        public void Grid(IDictionary options) { CallWithOptions(new object[] { "grid", "configure", Path }, options); }
        public void GridForget() { App.Call("grid", "forget", Path); }
        // Hides the widget but remembers its settings for the next Grid() call.
        public void GridRemove() { App.Call("grid", "remove", Path); }
        public OrderedDictionary GridInfo() { return ToDictionary(App.CallList("grid", "info", Path)); }
        public void GridPropagate(bool enabled) { App.Call("grid", "propagate", Path, enabled); }
        public void GridRowConfigure(object index, IDictionary options) { CallWithOptions(new object[] { "grid", "rowconfigure", Path, index }, options); }
        public void GridColumnConfigure(object index, IDictionary options) { CallWithOptions(new object[] { "grid", "columnconfigure", Path, index }, options); }

        public void Place() { Place(null); }
        public void Place(IDictionary options) { CallWithOptions(new object[] { "place", "configure", Path }, options); }
        public void PlaceForget() { App.Call("place", "forget", Path); }
        public OrderedDictionary PlaceInfo() { return ToDictionary(App.CallList("place", "info", Path)); }

        // ---- Events -----------------------------------------------------------------

        // When the script block returns 'break', the remaining default processing is skipped.
        public void Bind(string sequence, ScriptBlock script) { Bind(sequence, script, false); }
        public void Bind(string sequence, ScriptBlock script, bool add) { BindTo(Path, sequence, script, add); }
        public void Unbind(string sequence) { UnbindFrom(Path, sequence); }
        public void BindAll(string sequence, ScriptBlock script) { BindTo("all", sequence, script, true); }
        public void BindClass(string className, string sequence, ScriptBlock script) { BindTo(className, sequence, script, true); }

        private void BindTo(string tag, string sequence, ScriptBlock script, bool add)
        {
            TkWidget owner = tag == Path ? this : App.Root;
            TkCallback callback = App.Register(script, owner, CallbackKind.Event, "bind:" + tag + ":" + sequence);
            try { App.Call("bind", tag, sequence, (add ? "+" : "") + callback.Name + TkApp.EventFields); }
            catch { App.Release(callback.Name); throw; }
            if (!add) { App.ReleaseReplaced(callback); }
        }

        private void UnbindFrom(string tag, string sequence)
        {
            App.Call("bind", tag, sequence, "");
            TkCallback marker = new TkCallback();
            marker.Owner = this;
            marker.Key = "bind:" + tag + ":" + sequence;
            App.ReleaseReplaced(marker);
        }

        public void EventGenerate(string sequence) { EventGenerate(sequence, null); }
        public void EventGenerate(string sequence, IDictionary options) { CallWithOptions(new object[] { "event", "generate", Path, sequence }, options); }

        public string After(int milliseconds, ScriptBlock script) { return App.After(milliseconds, script); }
        public string AfterIdle(ScriptBlock script) { return App.After("idle", script); }
        public void AfterCancel(string id) { App.AfterCancel(id); }

        public void MainLoop() { App.MainLoop(); }
        public void Quit() { App.Quit(); }
        public void Update() { App.Call("update"); }
        public void UpdateIdleTasks() { App.Call("update", "idletasks"); }

        // Processes events until the given window is closed.
        public void WaitWindow(TkWidget window)
        {
            App.RunLoop(delegate { return !window.WinfoExists(); });
        }

        public void WaitVariable(TkVariable variable)
        {
            string trace = "set ::__pstkui_wait 1 ;#";
            App.Call("set", "::__pstkui_wait", "0");
            App.Call("trace", "add", "variable", variable.Name, "write", trace);
            try { App.RunLoop(delegate { return App.Call("set", "::__pstkui_wait") == "1"; }); }
            finally { if (!App.IsDestroyed) { App.Call("trace", "remove", "variable", variable.Name, "write", trace); } }
        }

        // ---- Windows and focus ------------------------------------------------------

        public virtual void Destroy() { App.Call("destroy", Path); }
        public void Focus() { App.Call("focus", Path); }
        public void FocusForce() { App.Call("focus", "-force", Path); }
        public TkWidget FocusGet() { return App.FindWidget(App.Call("focus")); }
        // Directs all input to this window (modal).
        public void GrabSet() { App.Call("grab", "set", Path); }
        public void GrabRelease() { App.Call("grab", "release", Path); }
        public void Lift() { App.Call("raise", Path); }
        public void Lower() { App.Call("lower", Path); }
        public void Bell() { App.Call("bell"); }

        public string ClipboardGet() { return App.Call("clipboard", "get"); }
        public void ClipboardClear() { App.Call("clipboard", "clear"); }
        public void ClipboardAppend(string text) { App.Call("clipboard", "append", "--", text); }

        // ---- winfo -----------------------------------------------------------------

        public string Winfo(string name) { return App.Call("winfo", name, Path); }
        internal int WinfoInt(string name) { return TclValue.ToInt(Winfo(name)); }

        public bool WinfoExists()
        {
            return !App.IsDestroyed && Winfo("exists") == "1";
        }

        public string WinfoClass() { return Winfo("class"); }
        public int WinfoWidth() { return WinfoInt("width"); }
        public int WinfoHeight() { return WinfoInt("height"); }
        public int WinfoReqWidth() { return WinfoInt("reqwidth"); }
        public int WinfoReqHeight() { return WinfoInt("reqheight"); }
        public int WinfoX() { return WinfoInt("x"); }
        public int WinfoY() { return WinfoInt("y"); }
        public int WinfoRootX() { return WinfoInt("rootx"); }
        public int WinfoRootY() { return WinfoInt("rooty"); }
        public int WinfoPointerX() { return WinfoInt("pointerx"); }
        public int WinfoPointerY() { return WinfoInt("pointery"); }
        public int WinfoScreenWidth() { return WinfoInt("screenwidth"); }
        public int WinfoScreenHeight() { return WinfoInt("screenheight"); }
        public bool WinfoViewable() { return Winfo("viewable") == "1"; }
        public TkWidget WinfoToplevel() { return App.FindWidget(Winfo("toplevel")); }

        public TkWidget[] WinfoChildren()
        {
            string[] paths = App.CallList("winfo", "children", Path);
            return Array.ConvertAll<string, TkWidget>(paths, App.FindWidget);
        }
    }

    // Window manager operations shared by the root window and Toplevel.
    public abstract class TkWindow : TkWidget
    {
        // The size given to Geometry(). Tk only reports it after the window has appeared.
        private Match requestedSize = Match.Empty;

        internal TkWindow(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }

        private string Wm(string command, params object[] arguments)
        {
            List<object> words = new List<object>(new object[] { "wm", command, Path });
            words.AddRange(arguments);
            return App.Call(words);
        }

        public string Title() { return Wm("title"); }
        public void Title(string title) { Wm("title", title); }
        public string Geometry() { return Wm("geometry"); }
        // e.g. '400x300' or '400x300+100+50'
        public void Geometry(string geometry)
        {
            Wm("geometry", geometry);
            Match size = Regex.Match(geometry ?? "", "^=?([0-9]+)x([0-9]+)");
            // An empty string returns to the size that the widgets need, and a position alone keeps the size.
            if (size.Success || String.IsNullOrEmpty(geometry)) { requestedSize = size; }
        }
        public void Resizable(bool width, bool height) { Wm("resizable", width, height); }
        public void MinSize(int width, int height) { Wm("minsize", width, height); }
        public void MaxSize(int width, int height) { Wm("maxsize", width, height); }
        public string Attributes(string name) { return Wm("attributes", "-" + OptionName(name)); }
        // e.g. Attributes('topmost', $true) or Attributes('alpha', 0.9)
        public void Attributes(string name, object value) { Wm("attributes", "-" + OptionName(name), value); }
        public void Iconify() { Wm("iconify"); }
        public void Deiconify() { Wm("deiconify"); }
        public void Withdraw() { Wm("withdraw"); }
        public void Transient(TkWidget master) { Wm("transient", master); }
        public void OverrideRedirect(bool enabled) { Wm("overrideredirect", enabled); }
        public void IconBitmap(string path) { Wm("iconbitmap", path); }
        public void IconPhoto(TkPhotoImage image) { Wm("iconphoto", image); }
        public void IconPhoto(TkPhotoImage image, bool applyToAll)
        {
            if (applyToAll) { Wm("iconphoto", "-default", image); } else { IconPhoto(image); }
        }

        // Returns the current state without arguments, otherwise changes it to normal, iconic, withdrawn or zoomed.
        public override string[] State(params string[] specification)
        {
            if (specification == null || specification.Length == 0) { return new string[] { Wm("state") }; }
            Wm("state", specification[0]);
            return specification;
        }

        // e.g. Protocol('WM_DELETE_WINDOW', { runs when the close button is pressed })
        public void Protocol(string name, ScriptBlock script)
        {
            TkCallback callback = App.Register(script, this, CallbackKind.Plain, "protocol:" + name);
            Wm("protocol", name, callback.Name);
            App.ReleaseReplaced(callback);
        }

        // Moves to the center of the screen, or of the parent window if a Toplevel has a visible one.
        // Shows the window if it is not visible yet.
        public void Center()
        {
            if (!WinfoViewable())
            {
                Withdraw();
                UpdateIdleTasks();
                // Move the window before showing it, so that it does not jump.
                if (requestedSize.Success) { MoveToCenter(TclValue.ToInt(requestedSize.Groups[1].Value), TclValue.ToInt(requestedSize.Groups[2].Value)); }
                else { MoveToCenter(WinfoReqWidth(), WinfoReqHeight()); }
                Deiconify();
            }
            UpdateIdleTasks();
            // The size may turn out differently, for example because of MinSize().
            if (WinfoViewable()) { MoveToCenter(WinfoWidth(), WinfoHeight()); }
            // Tk only moves the window when it is idle, and forgets about it if Windows redraws the frame before that.
            UpdateIdleTasks();
        }

        // Tk has ::tk::PlaceWindow for this, but it ignores the size given to Geometry() and overwrites the one given to MaxSize().
        private void MoveToCenter(int width, int height)
        {
            TkWidget parent = Master == null ? null : Master.WinfoToplevel();
            // The desktop may consist of several screens.
            int left = WinfoInt("vrootx"), top = WinfoInt("vrooty");
            int x, y;
            // WSL reports a position far outside the desktop until it has placed a new window.
            if (parent != null && parent.WinfoViewable() && parent.WinfoRootX() + parent.WinfoWidth() > left && parent.WinfoRootY() + parent.WinfoHeight() > top)
            {
                // Stay on the desktop.
                x = Math.Min(parent.WinfoRootX() + (parent.WinfoWidth() - width) / 2, left + WinfoInt("vrootwidth") - width);
                y = Math.Min(parent.WinfoRootY() + (parent.WinfoHeight() - height) / 2, top + WinfoInt("vrootheight") - height);
                x = Math.Max(x, left);
                // The menu bar of macOS covers the top of the screen.
                y = Math.Max(y, App.Call("tk", "windowingsystem") == "aqua" ? Math.Max(top, 22) : top);
            }
            else
            {
                // Keep the title bar on the screen if the window is larger.
                x = Math.Max((WinfoScreenWidth() - width) / 2, 0);
                y = Math.Max((WinfoScreenHeight() - height) / 2, 0);
            }
            Wm("geometry", String.Format(CultureInfo.InvariantCulture, "+{0}+{1}", x, y));
        }
    }

    // The root window returned by New-Tk. Equivalent of Tk in tkinter.
    public sealed class TkRoot : TkWindow
    {
        internal TkRoot(TkApp app) : base(app, null, ".", "tk") { }

        // Receives errors raised in callbacks. $_ is the ErrorRecord.
        public ScriptBlock ReportCallbackException
        {
            get { return App.ErrorReporter; }
            set { App.ErrorReporter = value; }
        }

        public string Eval(string script) { return App.Eval(script); }
    }

    public sealed class TkToplevel : TkWindow
    {
        internal TkToplevel(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }
    }
}
