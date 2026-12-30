// What PSTkUI needs from a Tcl interpreter with Tk. There are two implementations:
// NativeEngine runs Tcl/Tk inside the PowerShell process (Windows), and
// ProcessEngine runs it in a separate process (Linux and macOS).
using System;

namespace PSTkUI
{
    // Runs the script block behind a Tcl command. Returns a Tcl result code and must not throw.
    internal delegate int CommandHandler(string[] words, out object result);

    // Values passed to an engine are trees of string, byte[] and object[] (a Tcl list).
    internal abstract class TclEngine
    {
        internal const int Ok = 0;
        internal const int Error = 1;
        internal const int Break = 3;

        protected readonly CommandHandler Handler;
        // Lets PowerShell handle Ctrl+C and its own events. Returns false when the script is being stopped.
        protected readonly Func<bool> Pulse;

        protected TclEngine(CommandHandler handler, Func<bool> pulse)
        {
            Handler = handler;
            Pulse = pulse;
        }

        internal abstract bool IsAlive { get; }

        // Runs one Tcl command at the global level. With asList, the result is split into its elements.
        internal abstract int Eval(object[] words, bool asList, out string[] result);

        internal abstract void CreateCommand(string name);
        internal abstract void DeleteCommand(string name);

        // Waits for events and handles them. Returns after a short time even if nothing happens.
        internal abstract void DoOneEvent();

        // Between these calls, Pulse runs about every 100 ms while events are handled.
        internal abstract void StartPulse();
        internal abstract void StopPulse();

        internal abstract void Close();
    }
}
