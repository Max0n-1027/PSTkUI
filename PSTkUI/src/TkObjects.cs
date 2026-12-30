// Event arguments, variables, images and fonts.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Collections.Specialized;
using System.Globalization;
using System.Management.Automation;

namespace PSTkUI
{
    internal static class TclValue
    {
        internal static int? ToNullableInt(string text)
        {
            int value;
            return Int32.TryParse(text, NumberStyles.Integer, CultureInfo.InvariantCulture, out value) ? value : (int?)null;
        }

        internal static int ToInt(string text)
        {
            // Go through double because Tk may return values such as "12.0".
            return (int)Math.Round(ToDouble(text));
        }

        internal static double ToDouble(string text)
        {
            double value;
            if (!Double.TryParse(text, NumberStyles.Float, CultureInfo.InvariantCulture, out value))
            {
                throw new FormatException(Messages.Get("NotANumber", text));
            }
            return value;
        }

        internal static bool ToBool(string text)
        {
            switch (text.Trim().ToLowerInvariant())
            {
                case "1": case "true": case "yes": case "on": return true;
                case "0": case "false": case "no": case "off": case "": return false;
                default: return ToDouble(text) != 0;
            }
        }
    }

    // Passed to script blocks registered with Bind ($_ or the first argument).
    public sealed class TkEvent
    {
        private static readonly Dictionary<string, string> names = CreateNames();

        public string Type { get; private set; }
        public TkWidget Widget { get; private set; }
        public int? X { get; private set; }
        public int? Y { get; private set; }
        public int? XRoot { get; private set; }
        public int? YRoot { get; private set; }
        public int? Width { get; private set; }
        public int? Height { get; private set; }
        // Mouse button number
        public int? Num { get; private set; }
        // Mouse wheel movement (one notch = 120)
        public int? Delta { get; private set; }
        public string Char { get; private set; }
        public string KeySym { get; private set; }
        public int? KeyCode { get; private set; }
        public int State { get; private set; }
        public bool Shift { get { return (State & 0x1) != 0; } }
        public bool Control { get { return (State & 0x4) != 0; } }
        public bool Alt { get { return (State & 0x20000) != 0; } }
        public long Time { get; private set; }
        public string Detail { get; private set; }

        // The order of words must match TkApp.EventFields.
        internal TkEvent(TkApp app, string[] words)
        {
            Height = TclValue.ToNullableInt(words[4]);
            KeyCode = TclValue.ToNullableInt(words[5]);
            State = TclValue.ToNullableInt(words[6]) ?? 0;
            long time;
            Time = Int64.TryParse(words[7], out time) ? time : 0;
            Width = TclValue.ToNullableInt(words[8]);
            X = TclValue.ToNullableInt(words[9]);
            Y = TclValue.ToNullableInt(words[10]);
            Char = Known(words[11]);
            KeySym = Known(words[13]);
            Widget = app.FindWidget(words[15]);
            string name;
            Type = names.TryGetValue(words[16], out name) ? name : words[16];
            XRoot = TclValue.ToNullableInt(words[17]);
            YRoot = TclValue.ToNullableInt(words[18]);
            Delta = TclValue.ToNullableInt(words[19]);
            Num = TclValue.ToNullableInt(words[2]);
            Detail = Known(words[20]);
        }

        private static string Known(string text) { return text == "??" ? null : text; }

        private static Dictionary<string, string> CreateNames()
        {
            Dictionary<string, string> map = new Dictionary<string, string>();
            string[] pairs = ("2 KeyPress 3 KeyRelease 4 ButtonPress 5 ButtonRelease 6 Motion 7 Enter 8 Leave 9 FocusIn 10 FocusOut " +
                "12 Expose 15 Visibility 17 Destroy 18 Unmap 19 Map 22 Configure 35 VirtualEvent 36 Activate 37 Deactivate 38 MouseWheel").Split(' ');
            for (int i = 0; i < pairs.Length; i += 2) { map[pairs[i]] = pairs[i + 1]; }
            return map;
        }

        public override string ToString() { return Type + " (" + (Widget == null ? "" : Widget.Path) + ")"; }
    }

    // Passed to script blocks given to -ValidateCommand and -InvalidCommand.
    public sealed class TkValidation
    {
        internal static readonly string[] Fields = { "%d", "%i", "%P", "%s", "%S", "%v", "%V", "%W" };

        // insert, delete or other
        public string Action { get; private set; }
        public int Index { get; private set; }
        // The value if the change is accepted
        public string NewValue { get; private set; }
        public string OldValue { get; private set; }
        // The text being inserted or deleted
        public string Text { get; private set; }
        // key, focusin, focusout or forced
        public string Reason { get; private set; }
        public TkWidget Widget { get; private set; }

        internal TkValidation(TkApp app, string[] words)
        {
            Action = words[1] == "1" ? "insert" : (words[1] == "0" ? "delete" : "other");
            Index = TclValue.ToNullableInt(words[2]) ?? -1;
            NewValue = words[3];
            OldValue = words[4];
            Text = words[5];
            Reason = words[7];
            Widget = app.FindWidget(words[8]);
        }
    }

    public enum TkVariableType { String, Int, Double, Boolean }

    // Equivalent of StringVar, IntVar, DoubleVar and BooleanVar in tkinter.
    public sealed class TkVariable : ITclNamed
    {
        private readonly TkApp app;
        private string detached;

        public string Name { get; private set; }
        public TkVariableType Type { get; private set; }
        public object Value { get { return Get(); } set { Set(value); } }
        string ITclNamed.TclName { get { return Name; } }

        public TkVariable(TkWidget master, TkVariableType type, object value)
        {
            app = master.App;
            Type = type;
            Name = "PSVAR" + app.NextName("").Substring(1);
            if (Unwrap(value) == null) { value = type == TkVariableType.String ? (object)"" : 0; }
            Set(value);
            app.Track(this);
        }

        private static object Unwrap(object value) { return TkApp.Unwrap(value); }

        public object Get()
        {
            string text = detached ?? app.Call("set", Name);
            switch (Type)
            {
                case TkVariableType.Boolean:
                    return TclValue.ToBool(text);
                case TkVariableType.Double:
                    return TclValue.ToDouble(text);
                case TkVariableType.Int:
                    double number = Math.Truncate(TclValue.ToDouble(text));
                    if (number >= Int32.MinValue && number <= Int32.MaxValue) { return (int)number; }
                    return (long)number;
                default:
                    return text;
            }
        }

        public void Set(object value)
        {
            if (Type == TkVariableType.Boolean) { value = LanguagePrimitives.IsTrue(value); }
            if (detached != null) { detached = LanguagePrimitives.ConvertTo<string>(value is bool ? ((bool)value ? 1 : 0) : value); return; }
            app.Call("set", Name, value);
        }

        // mode is write, read or unset. $_ in the script block is the variable name.
        public void TraceAdd(string mode, ScriptBlock script)
        {
            TkCallback callback = app.Register(script, app.Root, CallbackKind.Plain, null);
            app.Call("trace", "add", "variable", Name, mode, callback.Name);
        }

        public void TraceClear()
        {
            foreach (string item in app.CallList("trace", "info", "variable", Name))
            {
                string[] parts = app.SplitList(item);
                app.Call("trace", "remove", "variable", Name, parts[0], parts[1]);
                app.Release(parts[1]);
            }
        }

        // Called when the application ends. The last value is kept on the .NET side from then on.
        internal void Detach()
        {
            try { detached = app.Call("set", Name); }
            catch (TclException) { detached = ""; }
        }

        public override string ToString() { return detached ?? (app.IsDestroyed ? "" : app.Call("set", Name)); }
    }

    // Equivalent of PhotoImage in tkinter. Reads PNG, GIF and PPM/PGM.
    public sealed class TkPhotoImage : ITclNamed
    {
        private readonly TkApp app;
        public string Name { get; private set; }
        string ITclNamed.TclName { get { return Name; } }

        public TkPhotoImage(TkWidget master, IDictionary options)
        {
            app = master.App;
            List<object> words = new List<object>(new object[] { "image", "create", "photo" });
            master.AppendOptions(words, options, false);
            Name = app.Call(words);
        }

        private TkPhotoImage(TkApp app)
        {
            this.app = app;
            Name = app.Call("image", "create", "photo");
        }

        public int Width() { return TclValue.ToInt(app.Call("image", "width", Name)); }
        public int Height() { return TclValue.ToInt(app.Call("image", "height", Name)); }
        public void Blank() { app.Call(Name, "blank"); }
        public void Put(string color, int x, int y) { app.Call(Name, "put", new object[] { new object[] { color } }, "-to", x, y); }
        public void Put(string color, int x1, int y1, int x2, int y2) { app.Call(Name, "put", color, "-to", x1, y1, x2, y2); }

        // Creates a new image enlarged by an integer factor.
        public TkPhotoImage Zoom(int factor)
        {
            TkPhotoImage copy = new TkPhotoImage(app);
            app.Call(copy.Name, "copy", Name, "-zoom", factor);
            return copy;
        }

        // Creates a new image reduced by an integer factor.
        public TkPhotoImage Subsample(int factor)
        {
            TkPhotoImage copy = new TkPhotoImage(app);
            app.Call(copy.Name, "copy", Name, "-subsample", factor);
            return copy;
        }

        public void Write(string path, string format) { app.Call(Name, "write", path, "-format", format); }
        public void Delete() { app.Call("image", "delete", Name); }
        public override string ToString() { return Name; }
    }

    // Equivalent of tkinter.font.Font.
    public sealed class TkFont : ITclNamed
    {
        private readonly TkWidget master;
        public string Name { get; private set; }
        string ITclNamed.TclName { get { return Name; } }

        // With null options, refer to an existing named font such as TkDefaultFont.
        public TkFont(TkWidget master, string name, IDictionary options)
        {
            this.master = master;
            Name = name;
            if (options == null)
            {
                if (Array.IndexOf(master.App.CallList("font", "names"), name) < 0)
                {
                    throw new ArgumentException(Messages.Get("FontNotFound", name));
                }
                return;
            }
            List<object> words = new List<object>(new object[] { "font", "create" });
            if (!String.IsNullOrEmpty(name)) { words.Add(name); }
            master.AppendOptions(words, options, false);
            Name = master.App.Call(words);
        }

        public void Configure(IDictionary options)
        {
            List<object> words = new List<object>(new object[] { "font", "configure", Name });
            master.AppendOptions(words, options, false);
            master.App.Call(words);
        }

        public string Cget(string option) { return master.App.Call("font", "configure", Name, "-" + TkWidget.OptionName(option)); }
        public OrderedDictionary Actual() { return TkWidget.ToDictionary(master.App.CallList("font", "actual", Name)); }
        public OrderedDictionary Metrics() { return TkWidget.ToDictionary(master.App.CallList("font", "metrics", Name)); }
        // Width of the rendered text in pixels
        public int Measure(string text) { return TclValue.ToInt(master.App.Call("font", "measure", Name, text)); }
        public override string ToString() { return Name; }
    }
}
