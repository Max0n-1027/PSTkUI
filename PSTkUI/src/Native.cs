// Minimal bridge to the Tcl/Tk C API on Windows. Used by NativeEngine.cs.
// Use C# 5 syntax only, so that Add-Type in Windows PowerShell 5.1 can compile it.
using System;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;

namespace PSTkUI
{
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
    internal delegate int ObjCmdProc(IntPtr clientData, IntPtr interp, int objc, IntPtr objv);

    [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
    internal delegate void TimerProc(IntPtr clientData);

    internal static class Native
    {
        internal const int TCL_EVAL_GLOBAL = 0x20000;

        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate void FnVoidPtr(IntPtr a);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate IntPtr FnPtr();
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate int FnInt();
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate int FnIntPtr(IntPtr a);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate int FnIntInt(int a);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate IntPtr FnPtrPtr(IntPtr a);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate void FnVoidPtrPtr(IntPtr a, IntPtr b);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate int FnEvalObjv(IntPtr interp, int objc, IntPtr[] objv, int flags);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate IntPtr FnNewUnicode([MarshalAs(UnmanagedType.LPWStr)] string text, int length);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate IntPtr FnGetUnicode(IntPtr obj, out int length);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate IntPtr FnNewBytes(byte[] data, int length);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate IntPtr FnNewList(int count, IntPtr[] items);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate int FnListElements(IntPtr interp, IntPtr list, out int count, out IntPtr items);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate void FnRefCount(IntPtr obj, IntPtr file, int line);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate IntPtr FnCreateCommand(IntPtr interp, [MarshalAs(UnmanagedType.LPStr)] string name, ObjCmdProc proc, IntPtr clientData, IntPtr deleteProc);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate int FnDeleteCommand(IntPtr interp, [MarshalAs(UnmanagedType.LPStr)] string name);
        [UnmanagedFunctionPointer(CallingConvention.Cdecl)] internal delegate IntPtr FnCreateTimer(int milliseconds, TimerProc proc, IntPtr clientData);

        internal static FnPtr CreateInterp;
        internal static FnVoidPtr DeleteInterp;
        internal static FnIntPtr TclInit;
        internal static FnIntPtr TkInit;
        internal static FnEvalObjv EvalObjv;
        internal static FnPtrPtr GetObjResult;
        internal static FnVoidPtrPtr SetObjResult;
        internal static FnVoidPtr ResetResult;
        internal static FnNewUnicode NewUnicodeObj;
        internal static FnGetUnicode GetUnicodeFromObj;
        internal static FnNewBytes NewByteArrayObj;
        internal static FnNewList NewListObj;
        internal static FnListElements ListObjGetElements;
        internal static FnCreateCommand CreateObjCommand;
        internal static FnDeleteCommand DeleteCommand;
        internal static FnIntInt DoOneEvent;
        internal static FnCreateTimer CreateTimerHandler;
        internal static FnVoidPtr DeleteTimerHandler;
        private static FnRefCount incrRef;
        private static FnRefCount decrRef;

        internal static string LibraryRoot;
        private static bool loaded;

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true, ExactSpelling = true)]
        private static extern IntPtr LoadLibraryExW(string path, IntPtr reserved, uint flags);

        [DllImport("kernel32.dll", CharSet = CharSet.Ansi, SetLastError = true, ExactSpelling = true)]
        private static extern IntPtr GetProcAddress(IntPtr module, string name);

        [DllImport("kernel32.dll", ExactSpelling = true)]
        internal static extern uint GetACP();

        [DllImport("user32.dll", ExactSpelling = true)]
        private static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);

        // Load the DLLs from absolute paths inside the module, unaffected by PATH or any installed Tcl/Tk.
        internal static void Load(string runtimeDirectory)
        {
            if (loaded) { return; }
            string bin = Path.Combine(runtimeDirectory, "bin");
            LoadModule(Path.Combine(bin, "zlib1.dll"));
            IntPtr tcl = LoadModule(Path.Combine(bin, "tcl86.dll"));
            IntPtr tk = LoadModule(Path.Combine(bin, "tk86.dll"));

            CreateInterp = Bind<FnPtr>(tcl, "Tcl_CreateInterp");
            DeleteInterp = Bind<FnVoidPtr>(tcl, "Tcl_DeleteInterp");
            TclInit = Bind<FnIntPtr>(tcl, "Tcl_Init");
            TkInit = Bind<FnIntPtr>(tk, "Tk_Init");
            EvalObjv = Bind<FnEvalObjv>(tcl, "Tcl_EvalObjv");
            GetObjResult = Bind<FnPtrPtr>(tcl, "Tcl_GetObjResult");
            SetObjResult = Bind<FnVoidPtrPtr>(tcl, "Tcl_SetObjResult");
            ResetResult = Bind<FnVoidPtr>(tcl, "Tcl_ResetResult");
            NewUnicodeObj = Bind<FnNewUnicode>(tcl, "Tcl_NewUnicodeObj");
            GetUnicodeFromObj = Bind<FnGetUnicode>(tcl, "Tcl_GetUnicodeFromObj");
            NewByteArrayObj = Bind<FnNewBytes>(tcl, "Tcl_NewByteArrayObj");
            NewListObj = Bind<FnNewList>(tcl, "Tcl_NewListObj");
            ListObjGetElements = Bind<FnListElements>(tcl, "Tcl_ListObjGetElements");
            CreateObjCommand = Bind<FnCreateCommand>(tcl, "Tcl_CreateObjCommand");
            DeleteCommand = Bind<FnDeleteCommand>(tcl, "Tcl_DeleteCommand");
            DoOneEvent = Bind<FnIntInt>(tcl, "Tcl_DoOneEvent");
            CreateTimerHandler = Bind<FnCreateTimer>(tcl, "Tcl_CreateTimerHandler");
            DeleteTimerHandler = Bind<FnVoidPtr>(tcl, "Tcl_DeleteTimerHandler");
            // Tcl_IncrRefCount / Tcl_DecrRefCount are C macros, so use the exported Db variants instead.
            incrRef = Bind<FnRefCount>(tcl, "Tcl_DbIncrRefCount");
            decrRef = Bind<FnRefCount>(tcl, "Tcl_DbDecrRefCount");

            Bind<FnVoidPtr>(tcl, "Tcl_FindExecutable")(IntPtr.Zero);
            LibraryRoot = Path.Combine(runtimeDirectory, "lib").Replace('\\', '/');
            loaded = true;
        }

        internal static void IncrRef(IntPtr obj) { incrRef(obj, IntPtr.Zero, 0); }
        internal static void DecrRef(IntPtr obj) { decrRef(obj, IntPtr.Zero, 0); }

        // Keep text sharp on high-DPI displays. Affects only windows created by this thread.
        internal static void EnableDpiAwareness()
        {
            try { SetThreadDpiAwarenessContext(new IntPtr(-2)); }
            catch (EntryPointNotFoundException) { }
        }

        private static IntPtr LoadModule(string path)
        {
            const uint LOAD_WITH_ALTERED_SEARCH_PATH = 0x8;
            IntPtr handle = LoadLibraryExW(path, IntPtr.Zero, LOAD_WITH_ALTERED_SEARCH_PATH);
            if (handle == IntPtr.Zero)
            {
                int error = Marshal.GetLastWin32Error();
                throw new DllNotFoundException(Messages.Get("LibraryLoadFailed", path, new Win32Exception(error).Message));
            }
            return handle;
        }

        private static T Bind<T>(IntPtr module, string name) where T : class
        {
            IntPtr address = GetProcAddress(module, name);
            if (address == IntPtr.Zero) { throw new EntryPointNotFoundException(name); }
            return (T)(object)Marshal.GetDelegateForFunctionPointer(address, typeof(T));
        }
    }
}
