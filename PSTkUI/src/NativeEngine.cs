// Runs Tcl/Tk inside the PowerShell process.
using System;
using System.Globalization;
using System.Runtime.InteropServices;
using System.Threading;

namespace PSTkUI
{
    internal sealed class NativeEngine : TclEngine
    {
        // Tcl timers belong to a thread, not to an interpreter.
        [ThreadStatic] private static IntPtr pulseToken;
        [ThreadStatic] private static Func<bool> activePulse;
        private static readonly TimerProc pulseProc = OnPulse;

        private readonly ObjCmdProc commandProc;
        private IntPtr interp;

        internal NativeEngine(string runtimeDirectory, string applicationName, bool dpiAware, CommandHandler handler, Func<bool> pulse)
            : base(handler, pulse)
        {
            if (Thread.CurrentThread.GetApartmentState() != ApartmentState.STA)
            {
                throw new InvalidOperationException(Messages.Get("StaRequired"));
            }
            Native.Load(runtimeDirectory);
            if (dpiAware) { Native.EnableDpiAwareness(); }
            commandProc = OnCommand;
            interp = Native.CreateInterp();
            try { Initialize(applicationName); }
            catch
            {
                Close();
                throw;
            }
        }

        private void Initialize(string applicationName)
        {
            string tclLibrary = Native.LibraryRoot + "/tcl8.6";
            Run("set", "tcl_library", tclLibrary);
            Run("set", "tk_library", Native.LibraryRoot + "/tk8.6");
            Run("set", "argv0", applicationName);
            Run("set", "argv", "");
            Run("set", "argc", "0");
            Run("set", "tcl_interactive", "0");
            if (Native.TclInit(interp) != Ok) { throw new TclException(ReadResult()); }
            Run("encoding", "dirs", new object[] { tclLibrary + "/encoding" });
            // Keep the default for unknown code pages. GUI text is passed as Unicode, so it is not affected.
            Run("catch", "encoding system cp" + Native.GetACP().ToString(CultureInfo.InvariantCulture));
            // The Tcl exit command would terminate the whole PowerShell process.
            Native.DeleteCommand(interp, "exit");
            if (Native.TkInit(interp) != Ok) { throw new TclException(ReadResult()); }
        }

        private void Run(params object[] words)
        {
            string[] result;
            if (Eval(words, false, out result) == Error) { throw new TclException(result[0]); }
        }

        internal override bool IsAlive { get { return interp != IntPtr.Zero; } }

        internal override void Close()
        {
            IntPtr handle = interp;
            interp = IntPtr.Zero;
            if (handle != IntPtr.Zero) { Native.DeleteInterp(handle); }
        }

        internal override int Eval(object[] words, bool asList, out string[] result)
        {
            IntPtr[] objv = new IntPtr[words.Length];
            int count = 0;
            try
            {
                for (; count < words.Length; count++)
                {
                    objv[count] = ToObj(words[count]);
                    Native.IncrRef(objv[count]);
                }
                int code = Native.EvalObjv(interp, count, objv, Native.TCL_EVAL_GLOBAL);
                if (code == Error || !asList) { result = new string[] { ReadResult() }; }
                else { code = ReadList(Native.GetObjResult(interp), out result); }
                return code;
            }
            finally
            {
                for (int i = 0; i < count; i++) { Native.DecrRef(objv[i]); }
            }
        }

        internal override void CreateCommand(string name)
        {
            Native.CreateObjCommand(interp, name, commandProc, IntPtr.Zero, IntPtr.Zero);
        }

        internal override void DeleteCommand(string name) { Native.DeleteCommand(interp, name); }

        private int OnCommand(IntPtr clientData, IntPtr callerInterp, int objc, IntPtr objv)
        {
            string[] words = new string[objc];
            for (int i = 0; i < objc; i++) { words[i] = FromObj(Marshal.ReadIntPtr(objv, i * IntPtr.Size)); }
            object result;
            int code = Handler(words, out result);
            if (result != null && interp != IntPtr.Zero) { Native.SetObjResult(interp, ToObj(result)); }
            return code;
        }

        // ---- Events -----------------------------------------------------------------

        internal override void DoOneEvent() { Native.DoOneEvent(0); }

        internal override void StartPulse()
        {
            activePulse = Pulse;
            pulseToken = Native.CreateTimerHandler(100, pulseProc, IntPtr.Zero);
        }

        internal override void StopPulse() { Native.DeleteTimerHandler(pulseToken); }

        private static void OnPulse(IntPtr clientData)
        {
            pulseToken = Native.CreateTimerHandler(100, pulseProc, IntPtr.Zero);
            activePulse();
        }

        // ---- Values -----------------------------------------------------------------

        private string ReadResult() { return FromObj(Native.GetObjResult(interp)); }

        private static string FromObj(IntPtr obj)
        {
            int length;
            IntPtr text = Native.GetUnicodeFromObj(obj, out length);
            return length == 0 ? "" : Marshal.PtrToStringUni(text, length);
        }

        private int ReadList(IntPtr list, out string[] result)
        {
            // Hold a reference so the elements survive if the internal representation is rebuilt.
            Native.IncrRef(list);
            try
            {
                int count;
                IntPtr items;
                int code = Native.ListObjGetElements(interp, list, out count, out items);
                if (code != Ok)
                {
                    result = new string[] { ReadResult() };
                    return code;
                }
                result = new string[count];
                for (int i = 0; i < count; i++) { result[i] = FromObj(Marshal.ReadIntPtr(items, i * IntPtr.Size)); }
                return code;
            }
            finally { Native.DecrRef(list); }
        }

        private static IntPtr ToObj(object value)
        {
            string text = value as string;
            if (text != null) { return Native.NewUnicodeObj(text, text.Length); }
            byte[] bytes = value as byte[];
            if (bytes != null) { return Native.NewByteArrayObj(bytes, bytes.Length); }
            object[] items = (object[])value;
            IntPtr[] objects = new IntPtr[items.Length];
            for (int i = 0; i < items.Length; i++) { objects[i] = ToObj(items[i]); }
            return Native.NewListObj(objects.Length, objects);
        }
    }
}
