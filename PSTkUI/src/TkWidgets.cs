// Operations specific to each widget type. For anything missing, use $widget.Call('subcommand', ...).
using System;
using System.Collections;
using System.Collections.Generic;
using System.Collections.Specialized;
using System.Globalization;
using System.Management.Automation;

namespace PSTkUI
{
    // Button, Checkbutton and Radiobutton
    public sealed class TkButton : TkWidget
    {
        internal TkButton(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }
        public string Invoke() { return Do("invoke"); }
        public void Flash() { Do("flash"); }
        public void Select() { Do("select"); }
        public void Deselect() { Do("deselect"); }
        public void Toggle() { Do("toggle"); }
    }

    public class TkEntry : TkWidget
    {
        internal TkEntry(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }
        public string Get() { return Do("get"); }
        public virtual void Set(object value) { Do("delete", 0, "end"); Do("insert", 0, value); }
        public void Insert(object index, string text) { Do("insert", index, text); }
        public void Delete(object index) { Do("delete", index); }
        public void Delete(object first, object last) { Do("delete", first, last); }
        public void ICursor(object index) { Do("icursor", index); }
        public int Index(object index) { return DoInt("index", index); }
        public void SelectAll() { SelectionRange(0, "end"); }
        public void SelectionRange(object start, object end) { Do("selection", "range", start, end); }
        public void SelectionClear() { Do("selection", "clear"); }
        public bool SelectionPresent() { return DoBool("selection", "present"); }
        public void XView(params object[] arguments) { App.Call(Prefixed("xview", arguments)); }
        public bool Validate() { return DoBool("validate"); }

        private List<object> Prefixed(string command, object[] arguments)
        {
            List<object> words = new List<object>(new object[] { Path, command });
            words.AddRange(Flatten(arguments));
            return words;
        }
    }

    public sealed class TkSpinbox : TkEntry
    {
        internal TkSpinbox(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }
        public override void Set(object value) { Do("set", value); }
        // direction is buttonup or buttondown (tk Spinbox only)
        public void Invoke(string direction) { Do("invoke", direction); }
    }

    public sealed class TtkCombobox : TkEntry
    {
        internal TtkCombobox(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }
        public override void Set(object value) { Do("set", value); }
        // Index of the selected item, or -1 if the value is not in the list.
        public int Current() { return DoInt("current"); }
        public void Current(int index) { Do("current", index); }
        public string[] Values() { return SplitList(Cget("values")); }
    }

    public sealed class TkText : TkWidget
    {
        internal TkText(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }

        // An unquoted 1.0 becomes the number 1 in PowerShell, so turn whole numbers back into "line.0".
        private static object At(object index)
        {
            object raw = TkApp.Unwrap(index);
            if (raw is double || raw is decimal || raw is float || raw is int)
            {
                double number = Convert.ToDouble(raw, CultureInfo.InvariantCulture);
                if (number == Math.Floor(number)) { return number.ToString("0", CultureInfo.InvariantCulture) + ".0"; }
                throw new ArgumentException(Messages.Get("TextIndexNotQuoted"));
            }
            return index;
        }

        // An index is 'line.column' (lines start at 1, columns at 0), 'end', 'insert' and so on.
        public void Insert(object index, string text) { Do("insert", At(index), text); }
        public void Insert(object index, string text, params string[] tags) { Do("insert", At(index), text, tags); }
        public string Get() { return Do("get", "1.0", "end-1c"); }
        public string Get(object index) { return Do("get", At(index)); }
        public string Get(object start, object end) { return Do("get", At(start), At(end)); }
        public void Set(string text) { Do("replace", "1.0", "end", text); }
        public void Clear() { Do("delete", "1.0", "end"); }
        public void Delete(object index) { Do("delete", At(index)); }
        public void Delete(object start, object end) { Do("delete", At(start), At(end)); }
        public void Replace(object start, object end, string text) { Do("replace", At(start), At(end), text); }
        public string Index(object index) { return Do("index", At(index)); }
        public bool Compare(object first, string comparison, object second) { return DoBool("compare", At(first), comparison, At(second)); }
        public void See(object index) { Do("see", At(index)); }

        // Returns the index of the match, or $null if there is none.
        public string Search(string pattern, object start) { return Search(pattern, start, "end", null); }
        public string Search(string pattern, object start, object stop, string[] switches)
        {
            List<object> words = new List<object>(new object[] { Path, "search" });
            if (switches != null) { foreach (string item in switches) { words.Add("-" + OptionName(item)); } }
            words.AddRange(new object[] { "--", pattern, At(start), At(stop) });
            string found = App.Call(words);
            return found.Length == 0 ? null : found;
        }

        public void TagAdd(string tag, object start, object end) { Do("tag", "add", tag, At(start), At(end)); }
        public void TagRemove(string tag, object start, object end) { Do("tag", "remove", tag, At(start), At(end)); }
        public void TagConfigure(string tag, IDictionary options) { Do("tag", "configure", tag, options); }
        public void TagDelete(string tag) { Do("tag", "delete", tag); }
        public string[] TagNames() { return DoList("tag", "names"); }
        public string[] TagRanges(string tag) { return DoList("tag", "ranges", tag); }
        public void TagBind(string tag, string sequence, ScriptBlock script)
        {
            Do("tag", "bind", tag, sequence, App.Register(script, this, CallbackKind.Event, null).Name + TkApp.EventFields);
        }

        public void MarkSet(string mark, object index) { Do("mark", "set", mark, At(index)); }
        public void MarkUnset(string mark) { Do("mark", "unset", mark); }
        public void WindowCreate(object index, TkWidget window) { Do("window", "create", At(index), "-window", window); }
        public void ImageCreate(object index, TkPhotoImage image) { Do("image", "create", At(index), "-image", image); }

        // Available when created with -Undo $true.
        public void EditUndo() { Do("edit", "undo"); }
        public void EditRedo() { Do("edit", "redo"); }
        public void EditReset() { Do("edit", "reset"); }
        public bool EditModified() { return DoBool("edit", "modified"); }
        public void EditModified(bool modified) { Do("edit", "modified", modified); }
    }

    public sealed class TkListbox : TkWidget
    {
        internal TkListbox(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }

        // Arrays are accepted too, e.g. Insert('end', $names)
        public void Insert(object index, params object[] items)
        {
            List<object> words = new List<object>(new object[] { Path, "insert", index });
            words.AddRange(Flatten(items));
            App.Call(words);
        }

        public void Delete(object index) { Do("delete", index); }
        public void Delete(object first, object last) { Do("delete", first, last); }
        public string Get(object index) { return Do("get", index); }
        public string[] Get(object first, object last) { return DoList("get", first, last); }
        public int Size() { return DoInt("size"); }
        public int[] CurSelection() { return Array.ConvertAll<string, int>(DoList("curselection"), TclValue.ToInt); }
        public void SelectionSet(object index) { Do("selection", "set", index); }
        public void SelectionSet(object first, object last) { Do("selection", "set", first, last); }
        public void SelectionClear(object first, object last) { Do("selection", "clear", first, last); }
        public bool SelectionIncludes(object index) { return DoBool("selection", "includes", index); }
        public void Activate(object index) { Do("activate", index); }
        public void See(object index) { Do("see", index); }
        public int Nearest(int y) { return DoInt("nearest", y); }
        public void ItemConfigure(object index, IDictionary options) { Do("itemconfigure", index, options); }
    }

    public sealed class TkCanvas : TkWidget
    {
        internal TkCanvas(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }

        // Pass the coordinates followed by a hashtable of options. Returns the item ID.
        // e.g. CreateLine(0, 0, 100, 50, @{ fill = 'red'; width = 2 })
        public int CreateLine(params object[] arguments) { return CreateItem("line", arguments); }
        public int CreateRectangle(params object[] arguments) { return CreateItem("rectangle", arguments); }
        public int CreateOval(params object[] arguments) { return CreateItem("oval", arguments); }
        public int CreatePolygon(params object[] arguments) { return CreateItem("polygon", arguments); }
        public int CreateArc(params object[] arguments) { return CreateItem("arc", arguments); }
        public int CreateText(params object[] arguments) { return CreateItem("text", arguments); }
        public int CreateImage(params object[] arguments) { return CreateItem("image", arguments); }
        public int CreateWindow(params object[] arguments) { return CreateItem("window", arguments); }

        private int CreateItem(string kind, object[] arguments)
        {
            List<object> words = new List<object>(new object[] { "create", kind });
            words.AddRange(Flatten(arguments));
            return DoInt(words.ToArray());
        }

        public double[] Coords(object item) { return ToDoubles(DoList("coords", item)); }
        public void Coords(object item, params object[] coordinates)
        {
            List<object> words = new List<object>(new object[] { Path, "coords", item });
            words.AddRange(Flatten(coordinates));
            App.Call(words);
        }

        public void Move(object item, double dx, double dy) { Do("move", item, dx, dy); }
        public void Scale(object item, double x, double y, double scaleX, double scaleY) { Do("scale", item, x, y, scaleX, scaleY); }
        public void Delete(params object[] items)
        {
            List<object> words = new List<object>(new object[] { Path, "delete" });
            words.AddRange(Flatten(items));
            App.Call(words);
        }

        public string ItemCget(object item, string option) { return Do("itemcget", item, "-" + OptionName(option)); }
        public void ItemConfigure(object item, IDictionary options) { Do("itemconfigure", item, options); }
        public string Type(object item) { return Do("type", item); }
        public double[] BBox(object item) { return ToDoubles(DoList("bbox", item)); }
        public string[] GetTags(object item) { return DoList("gettags", item); }
        public int[] FindAll() { return Find("all"); }
        public int[] FindWithTag(object item) { return Find("withtag", item); }
        public int[] FindClosest(double x, double y) { return Find("closest", x, y); }
        public int[] FindOverlapping(double x1, double y1, double x2, double y2) { return Find("overlapping", x1, y1, x2, y2); }
        public int[] FindEnclosed(double x1, double y1, double x2, double y2) { return Find("enclosed", x1, y1, x2, y2); }

        private int[] Find(params object[] specification)
        {
            List<object> words = new List<object>(new object[] { "find" });
            words.AddRange(specification);
            return Array.ConvertAll<string, int>(DoList(words.ToArray()), TclValue.ToInt);
        }

        public void TagRaise(object item) { Do("raise", item); }
        public void TagLower(object item) { Do("lower", item); }
        public void TagBind(object item, string sequence, ScriptBlock script)
        {
            Do("bind", item, sequence, App.Register(script, this, CallbackKind.Event, null).Name + TkApp.EventFields);
        }

        // Converts window coordinates to canvas coordinates (needed when the canvas is scrolled).
        public double CanvasX(int x) { return TclValue.ToDouble(Do("canvasx", x)); }
        public double CanvasY(int y) { return TclValue.ToDouble(Do("canvasy", y)); }

        private static double[] ToDoubles(string[] values) { return Array.ConvertAll<string, double>(values, TclValue.ToDouble); }
    }

    public sealed class TkMenu : TkWidget
    {
        internal TkMenu(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }
        public void AddCommand(IDictionary options) { Do("add", "command", options); }
        public void AddCascade(IDictionary options) { Do("add", "cascade", options); }
        public void AddCheckbutton(IDictionary options) { Do("add", "checkbutton", options); }
        public void AddRadiobutton(IDictionary options) { Do("add", "radiobutton", options); }
        public void AddSeparator() { Do("add", "separator"); }
        // type is command, cascade, checkbutton, radiobutton or separator.
        public void Insert(object index, string type, IDictionary options) { Do("insert", index, type, options); }
        public void Delete(object index) { Do("delete", index); }
        public void Delete(object first, object last) { Do("delete", first, last); }
        public string EntryCget(object index, string option) { return Do("entrycget", index, "-" + OptionName(option)); }
        public void EntryConfigure(object index, IDictionary options) { Do("entryconfigure", index, options); }
        public string Invoke(object index) { return Do("invoke", index); }
        // Index of the entry, or $null if there is no match.
        public int? Index(object index) { return TclValue.ToNullableInt(Do("index", index)); }
        // Shows the menu as a context menu. Pass $_.XRoot and $_.YRoot as the coordinates.
        public void Popup(int x, int y) { App.Call("tk_popup", this, x, y); }
    }

    public sealed class TkScale : TkWidget
    {
        internal TkScale(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }
        public double Get() { return TclValue.ToDouble(Do("get")); }
        public void Set(double value) { Do("set", value); }
    }

    public sealed class TkScrollbar : TkWidget
    {
        internal TkScrollbar(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }
        public double[] Get() { return Array.ConvertAll<string, double>(DoList("get"), TclValue.ToDouble); }
        public void Set(object first, object last) { Do("set", first, last); }
    }

    public sealed class TkPanedWindow : TkWidget
    {
        internal TkPanedWindow(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }
        public void Add(TkWidget child) { Do("add", child); }
        public void Add(TkWidget child, IDictionary options) { Do("add", child, options); }
        public void Forget(TkWidget child) { Do("forget", child); }
        public string[] Panes() { return DoList("panes"); }
        // The following two are for the ttk PanedWindow only.
        public int SashPos(int index) { return DoInt("sashpos", index); }
        public void SashPos(int index, int position) { Do("sashpos", index, position); }
    }

    public sealed class TtkNotebook : TkWidget
    {
        internal TtkNotebook(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }
        public void Add(TkWidget child) { Do("add", child); }
        // e.g. Add($frame, @{ text = 'Settings' })
        public void Add(TkWidget child, IDictionary options) { Do("add", child, options); }
        public void Insert(object position, TkWidget child, IDictionary options) { Do("insert", position, child, options); }
        public void Forget(object tab) { Do("forget", tab); }
        public void Hide(object tab) { Do("hide", tab); }
        // Returns the content of the selected tab.
        public TkWidget Select() { return App.FindWidget(Do("select")); }
        public void Select(object tab) { Do("select", tab); }
        public int Index(object tab) { return DoInt("index", tab); }
        public string Tab(object tab, string option) { return Do("tab", tab, "-" + OptionName(option)); }
        public void Tab(object tab, IDictionary options) { Do("tab", tab, options); }
        public TkWidget[] Tabs() { return Array.ConvertAll<string, TkWidget>(DoList("tabs"), App.FindWidget); }
        // Allows switching tabs with Ctrl+Tab.
        public void EnableTraversal() { App.Call("ttk::notebook::enableTraversal", this); }
    }

    public sealed class TtkProgressbar : TkWidget
    {
        internal TtkProgressbar(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }
        public void Start() { Do("start"); }
        public void Start(int intervalMilliseconds) { Do("start", intervalMilliseconds); }
        public void Stop() { Do("stop"); }
        public void Step() { Do("step"); }
        public void Step(double amount) { Do("step", amount); }
    }

    public sealed class TtkTreeview : TkWidget
    {
        internal TtkTreeview(TkApp app, TkWidget master, string path, string type) : base(app, master, path, type) { }

        // Use '' as the parent for top-level items. Returns the item ID.
        // e.g. Insert('', 'end', @{ text = 'Name'; values = @('value 1', 'value 2') })
        public string Insert(object parent, object index, IDictionary options)
        {
            // Tk only accepts -id in first position, but hashtables are unordered, so rearrange them.
            OrderedDictionary ordered = new OrderedDictionary();
            foreach (DictionaryEntry entry in options)
            {
                string name = OptionName(entry.Key);
                if (name == "id") { ordered.Insert(0, name, entry.Value); } else { ordered.Add(name, entry.Value); }
            }
            return Do("insert", parent, index, ordered);
        }
        public void Delete(params object[] items) { Do("delete", Flatten(items)); }
        public bool Exists(object item) { return DoBool("exists", item); }
        public void Move(object item, object parent, object index) { Do("move", item, parent, index); }
        public void See(object item) { Do("see", item); }
        public int Index(object item) { return DoInt("index", item); }
        public string Next(object item) { return Do("next", item); }
        public string Prev(object item) { return Do("prev", item); }
        public string ParentOf(object item) { return Do("parent", item); }
        public string[] Children() { return DoList("children", ""); }
        public string[] Children(object item) { return DoList("children", item); }

        public OrderedDictionary Item(object item) { return ToDictionary(DoList("item", item)); }
        public string Item(object item, string option) { return Do("item", item, "-" + OptionName(option)); }
        public void Item(object item, IDictionary options) { Do("item", item, options); }
        public string[] Values(object item) { return DoList("item", item, "-values"); }

        // Reads and writes column values
        public string Set(object item, object column) { return Do("set", item, column); }
        public void Set(object item, object column, object value) { Do("set", item, column, value); }

        // column is a column name, a number such as '#1', or '#0' for the tree column
        public void Heading(object column, IDictionary options) { Do("heading", column, options); }
        public string Heading(object column, string option) { return Do("heading", column, "-" + OptionName(option)); }
        public void Column(object column, IDictionary options) { Do("column", column, options); }
        public string Column(object column, string option) { return Do("column", column, "-" + OptionName(option)); }

        public string[] Selection() { return DoList("selection"); }
        public void SelectionSet(params object[] items) { Do("selection", "set", Flatten(items)); }
        public void SelectionAdd(params object[] items) { Do("selection", "add", Flatten(items)); }
        public void SelectionRemove(params object[] items) { Do("selection", "remove", Flatten(items)); }
        public string FocusItem() { return Do("focus"); }
        public void FocusItem(object item) { Do("focus", item); }

        // Finds the row, column or region at the given coordinates.
        public string IdentifyRow(int y) { return Do("identify", "row", 0, y); }
        public string IdentifyColumn(int x) { return Do("identify", "column", x, 0); }
        public string IdentifyRegion(int x, int y) { return Do("identify", "region", x, y); }

        public void TagConfigure(string tag, IDictionary options) { Do("tag", "configure", tag, options); }
        public void TagBind(string tag, string sequence, ScriptBlock script)
        {
            Do("tag", "bind", tag, sequence, App.Register(script, this, CallbackKind.Event, null).Name + TkApp.EventFields);
        }
    }
}
