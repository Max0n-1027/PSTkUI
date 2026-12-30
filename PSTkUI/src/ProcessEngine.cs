// Runs Tcl/Tk in a separate process that executes host.tcl.
// macOS only allows windows on the main thread of a process, and PowerShell runs scripts on another one.
// Linux uses the same engine, which also keeps PowerShell alive if the connection to the display is lost.
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Text;

namespace PSTkUI
{
    internal sealed class ProcessEngine : TclEngine
    {
        // All windows of a thread share one process, so that one event loop serves them all.
        [ThreadStatic] private static HostProcess current;

        private readonly HostProcess host;
        private readonly string name;
        private bool closed;

        internal ProcessEngine(string moduleRoot, string runtimeDirectory, string tclsh, string applicationName, CommandHandler handler, Func<bool> pulse)
            : base(handler, pulse)
        {
            if (current == null || !current.IsAlive) { current = new HostProcess(moduleRoot, runtimeDirectory, tclsh); }
            host = current;
            name = host.Add(this);
            try
            {
                string[] result;
                string locale = CultureInfo.CurrentUICulture.Name.Replace('-', '_');
                if (Request("create", out result, applicationName, locale) != Ok)
                {
                    throw new TclException(Messages.Get("DisplayRequired", result[0]));
                }
            }
            catch
            {
                closed = true;
                host.Remove(name);
                throw;
            }
        }

        internal override bool IsAlive { get { return !closed && host.IsAlive; } }

        internal override void Close()
        {
            if (closed) { return; }
            string[] result;
            try { if (host.IsAlive) { Request("delete", out result); } }
            catch (TclException) { }
            finally
            {
                closed = true;
                host.Remove(name);
            }
        }

        internal override int Eval(object[] words, bool asList, out string[] result)
        {
            string[] fields = new string[words.Length];
            for (int i = 0; i < words.Length; i++) { fields[i] = Format(words[i]); }
            return Request(asList ? "list" : "eval", out result, fields);
        }

        internal override void CreateCommand(string command)
        {
            string[] result;
            Request("alias", out result, command);
        }

        internal override void DeleteCommand(string command)
        {
            string[] result;
            Request("eval", out result, "rename", command, "");
        }

        internal override void DoOneEvent()
        {
            string[] result;
            Request("step", out result);
        }

        // The host process sends pulses whenever it handles events.
        internal override void StartPulse() { }
        internal override void StopPulse() { }

        // Sends a request and serves the callbacks that arrive until it is finished.
        private int Request(string type, out string[] result, params string[] arguments)
        {
            string[] request = new string[arguments.Length + 2];
            request[0] = type;
            request[1] = name;
            arguments.CopyTo(request, 2);
            host.Send(request);
            while (true)
            {
                string[] message = host.Receive();
                switch (message[0])
                {
                    case "result":
                        result = Skip(message, 2);
                        return Int32.Parse(message[1], CultureInfo.InvariantCulture);
                    case "call":
                        object value;
                        int code = host.Find(message[1]).Handler(Skip(message, 2), out value);
                        host.Send("return", code.ToString(CultureInfo.InvariantCulture), value == null ? "" : Format(value));
                        break;
                    case "pulse":
                        // When the script is being stopped, name the application to close. This also ends its dialogs.
                        host.Send("return", "0", Pulse() ? "" : name);
                        break;
                    case "output":
                        Console.Out.Write(message[1]);
                        break;
                }
            }
        }

        private static string[] Skip(string[] items, int count)
        {
            string[] rest = new string[items.Length - count];
            Array.Copy(items, count, rest, 0, rest.Length);
            return rest;
        }

        // ---- Values -----------------------------------------------------------------

        private static string Format(object value)
        {
            string text = value as string;
            if (text != null) { return text; }
            StringBuilder builder = new StringBuilder();
            byte[] bytes = value as byte[];
            if (bytes != null)
            {
                // Tcl treats a string of characters below 256 as binary data.
                foreach (byte item in bytes) { builder.Append((char)item); }
                return builder.ToString();
            }
            foreach (object item in (object[])value)
            {
                if (builder.Length > 0) { builder.Append(' '); }
                AppendElement(builder, Format(item));
            }
            return builder.ToString();
        }

        // Quotes an element of a list in the same way as Tcl: with braces if possible, otherwise with backslashes.
        private static void AppendElement(StringBuilder builder, string text)
        {
            const string special = " ;\"$[]\n\r\t\v\f{}\\#";
            const string escaped = " ;\"$[]nrtvf{}\\#";
            if (text.IndexOfAny(new char[] { '{', '}', '\\' }) < 0)
            {
                bool plain = text.Length > 0 && text[0] != '#' && text.IndexOfAny(special.ToCharArray(0, 11)) < 0;
                builder.Append(plain ? text : "{" + text + "}");
                return;
            }
            foreach (char c in text)
            {
                int index = special.IndexOf(c);
                if (index < 0) { builder.Append(c); }
                else { builder.Append('\\').Append(escaped[index]); }
            }
        }
    }

    // The process and the message format. See host.tcl for a description.
    internal sealed class HostProcess
    {
        private readonly Process process;
        private readonly Stream input;
        private readonly Stream output;
        private readonly StringBuilder errors = new StringBuilder();
        private readonly Dictionary<string, ProcessEngine> engines = new Dictionary<string, ProcessEngine>();
        private int sequence;

        internal bool IsAlive { get; private set; }

        internal HostProcess(string moduleRoot, string runtimeDirectory, string tclsh)
        {
            ProcessStartInfo info = new ProcessStartInfo();
            info.UseShellExecute = false;
            info.CreateNoWindow = true;
            info.RedirectStandardInput = true;
            info.RedirectStandardOutput = true;
            info.RedirectStandardError = true;
            string arguments = Quote(Path.Combine(Path.Combine(moduleRoot, "src"), "host.tcl"));
            if (Path.DirectorySeparatorChar == '\\')
            {
                info.FileName = tclsh;
                info.Arguments = arguments;
            }
            else
            {
                // Ctrl+C reaches every process of the terminal, but only PowerShell should react to it.
                // Installing a module from an archive loses the permission to execute files, so restore it.
                info.FileName = "/bin/sh";
                info.Arguments = "-c \"trap '' INT; [ -x \\\"$0\\\" ] || chmod a+x \\\"$0\\\"; exec \\\"$0\\\" \\\"$@\\\"\" " + Quote(tclsh) + " " + arguments;
            }
            if (runtimeDirectory != null)
            {
                // Use the bundled libraries, whatever is configured for an installed Tcl/Tk.
                string library = Path.Combine(runtimeDirectory, "lib");
                info.EnvironmentVariables["TCL_LIBRARY"] = Path.Combine(library, "tcl8.6");
                info.EnvironmentVariables["TK_LIBRARY"] = Path.Combine(library, "tk8.6");
                info.EnvironmentVariables.Remove("TCLLIBPATH");
            }
            try { process = Process.Start(info); }
            catch (Win32Exception ex)
            {
                throw new DllNotFoundException(Messages.Get("LibraryLoadFailed", tclsh, ex.Message));
            }
            input = process.StandardInput.BaseStream;
            output = process.StandardOutput.BaseStream;
            process.ErrorDataReceived += delegate(object sender, DataReceivedEventArgs e)
            {
                if (e.Data != null) { lock (errors) { errors.AppendLine(e.Data); } }
            };
            process.BeginErrorReadLine();
            IsAlive = true;
        }

        private static string Quote(string text) { return "\"" + text.Replace("\"", "\\\"") + "\""; }

        internal string Add(ProcessEngine engine)
        {
            string name = "app" + (++sequence).ToString(CultureInfo.InvariantCulture);
            engines[name] = engine;
            return name;
        }

        internal ProcessEngine Find(string name) { return engines[name]; }

        // The process ends together with its last window.
        internal void Remove(string name)
        {
            engines.Remove(name);
            if (engines.Count == 0 && IsAlive) { Stop(); }
        }

        private void Stop()
        {
            IsAlive = false;
            try { input.Dispose(); }
            catch (IOException) { }
            if (!process.WaitForExit(2000))
            {
                try { process.Kill(); }
                catch (InvalidOperationException) { }
            }
            // Waits until the error output has been read completely.
            process.WaitForExit();
            process.Dispose();
        }

        private Exception Lost()
        {
            if (IsAlive) { Stop(); }
            lock (errors) { return new TclException(Messages.Get("HostExited", errors.ToString().Trim())); }
        }

        internal void Send(params string[] fields)
        {
            if (!IsAlive) { throw Lost(); }
            int size = 0;
            foreach (string field in fields) { size += 4 + field.Length * 2; }
            byte[] message = new byte[8 + size];
            int offset = 0;
            WriteInt(message, ref offset, fields.Length);
            WriteInt(message, ref offset, size);
            foreach (string field in fields)
            {
                WriteInt(message, ref offset, field.Length * 2);
                // Unlike Encoding.Unicode, this keeps unpaired surrogates.
                Buffer.BlockCopy(field.ToCharArray(), 0, message, offset, field.Length * 2);
                offset += field.Length * 2;
            }
            try
            {
                input.Write(message, 0, message.Length);
                input.Flush();
            }
            catch (IOException) { throw Lost(); }
        }

        internal string[] Receive()
        {
            byte[] header = Read(8);
            string[] fields = new string[BitConverter.ToInt32(header, 0)];
            byte[] body = Read(BitConverter.ToInt32(header, 4));
            int offset = 0;
            for (int i = 0; i < fields.Length; i++)
            {
                int length = BitConverter.ToInt32(body, offset);
                char[] text = new char[length / 2];
                Buffer.BlockCopy(body, offset + 4, text, 0, length);
                fields[i] = new string(text);
                offset += 4 + length;
            }
            return fields;
        }

        private static void WriteInt(byte[] buffer, ref int offset, int value)
        {
            BitConverter.GetBytes(value).CopyTo(buffer, offset);
            offset += 4;
        }

        private byte[] Read(int count)
        {
            byte[] buffer = new byte[count];
            for (int offset = 0; offset < count; )
            {
                int length = 0;
                try { length = output.Read(buffer, offset, count - offset); }
                catch (IOException) { }
                if (length == 0) { throw Lost(); }
                offset += length;
            }
            return buffer;
        }
    }
}
