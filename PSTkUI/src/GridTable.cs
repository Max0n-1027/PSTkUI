// The data behind Out-TkGridView: reads the cells of each object, filters and sorts them.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.Management.Automation;
using System.Text;
using System.Text.RegularExpressions;

namespace PSTkUI
{
    public sealed class GridColumn
    {
        internal string Property;
        internal ScriptBlock Script;
        internal bool IsType;
        public string Name { get; internal set; }
        public bool AlignRight { get; internal set; }
        // The text that needs the most space, to choose a width for the column.
        public string Widest { get; internal set; }
    }

    // Objects are only read while rows are added. The rest also works on another thread.
    public sealed class GridTable
    {
        private const int MaximumWidth = 60;
        private const int MaximumLength = 1000;
        private const NumberStyles NumberText = NumberStyles.AllowLeadingWhite | NumberStyles.AllowTrailingWhite |
            NumberStyles.AllowLeadingSign | NumberStyles.AllowDecimalPoint | NumberStyles.AllowThousands;

        // Colors and links that PowerShell 7 adds to some texts, such as file names.
        private static readonly Regex escapeSequence = new Regex("\x1b(?:\\[[0-?]*[ -/]*[@-~]|\\][^\x07\x1b]*(?:\x07|\x1b\\\\))");
        private static readonly Regex lineBreak = new Regex("[\r\n\t]+");
        private static readonly Regex word = new Regex("(?:\"[^\"]*\"|[^\\s\"])+");
        private static readonly Regex columnWord = new Regex("^(\"[^\"]*\"|[^\":]+):(.*)$");

        private sealed class Row
        {
            internal object Source;
            internal string[] Text;
            // What a cell is sorted by: null, a number, a date and so on, or the text.
            internal object[] Keys;
        }

        private readonly List<GridColumn> columns = new List<GridColumn>();
        private readonly List<Row> rows = new List<Row>();

        public GridColumn[] Columns { get { return columns.ToArray(); } }
        public int Count { get { return rows.Count; } }
        public object Source(int row) { return rows[row].Source; }
        public string[] Text(int row) { return rows[row].Text; }

        // ---- Columns ----------------------------------------------------------------

        // Pass either a property or a script block that calculates the value. Without both, the column shows the object itself.
        public void AddColumn(string name, string property, ScriptBlock script, bool alignRight)
        {
            columns.Add(CreateColumn(name, property, script, alignRight));
        }

        private static GridColumn CreateColumn(string name, string property, ScriptBlock script, bool alignRight)
        {
            GridColumn column = new GridColumn();
            column.Name = name;
            column.Property = String.IsNullOrEmpty(property) ? null : property;
            column.Script = script;
            column.AlignRight = alignRight;
            column.Widest = "";
            return column;
        }

        // Adds a column for each property that at least one of the objects has.
        public void AddPropertyColumns(IEnumerable objects)
        {
            HashSet<string> names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (object item in objects)
            {
                PSObject source = PSObject.AsPSObject(item);
                HashSet<string> data = source.BaseObject is PSCustomObject ? null : GetDataNames(source);
                foreach (PSPropertyInfo property in source.Properties)
                {
                    if (data != null && !data.Contains(property.Name)) { continue; }
                    if (names.Add(property.Name)) { AddColumn(property.Name, property.Name, null, false); }
                }
            }
        }

        // XML elements and rows of a DataTable also have the properties of their .NET class. Like Format-Table, leave them out.
        private static HashSet<string> GetDataNames(PSObject source)
        {
            HashSet<string> names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (string view in new string[] { "psadapted", "psextended" })
            {
                PSMemberSet members = source.Members[view] as PSMemberSet;
                if (members == null) { continue; }
                foreach (PSMemberInfo member in members.Members) { names.Add(member.Name); }
            }
            return names;
        }

        // If there are values such as strings and numbers, shows each object as one value, and also its type if the types differ.
        // Returns false if there are none.
        public bool AddValueColumns(IEnumerable objects)
        {
            bool found = false;
            HashSet<Type> types = new HashSet<Type>();
            foreach (object item in objects)
            {
                object raw = TkApp.Unwrap(item);
                found |= IsScalar(raw);
                types.Add(raw.GetType());
            }
            if (!found) { return false; }
            AddColumn(Messages.Get("GridValue"), null, null, false);
            if (types.Count > 1)
            {
                GridColumn column = CreateColumn(Messages.Get("GridType"), null, null, false);
                column.IsType = true;
                columns.Add(column);
            }
            return true;
        }

        private static bool IsScalar(object raw)
        {
            return raw is string || raw is decimal || raw is Enum || raw is DateTime || raw is DateTimeOffset || raw is TimeSpan ||
                raw is Guid || raw is Version || raw is Uri || raw.GetType().IsPrimitive;
        }

        // ---- Rows -------------------------------------------------------------------

        public void AddRow(object source)
        {
            Row row = new Row();
            row.Source = source;
            row.Text = new string[columns.Count];
            row.Keys = new object[columns.Count];
            PSObject wrapped = PSObject.AsPSObject(source);
            for (int i = 0; i < columns.Count; i++)
            {
                GridColumn column = columns[i];
                object value = column.IsType ? TkApp.Unwrap(source).GetType().Name
                    : column.Script != null ? Run(column.Script, source)
                    : column.Property != null ? Read(wrapped, column.Property) : source;
                row.Text[i] = ToText(value);
                // Some views format a property as text. Sort by the property then, e.g. by the date instead of its text.
                if (TkApp.Unwrap(value) is string && column.Name != column.Property) { value = Read(wrapped, column.Name) ?? value; }
                row.Keys[i] = ToKey(value, row.Text[i]);
            }
            rows.Add(row);
        }

        // Call this once after adding all rows.
        public void Complete()
        {
            for (int i = 0; i < columns.Count; i++)
            {
                GridColumn column = columns[i];
                if (ConvertNumbers(i)) { column.AlignRight = true; }
                int width = -1;
                foreach (Row row in rows)
                {
                    if (column.AlignRight) { row.Text[i] = row.Text[i].Trim(); }
                    int current = Width(row.Text[i]);
                    if (current > width) { width = current; column.Widest = row.Text[i]; }
                }
                if (column.Widest.Length > MaximumWidth) { column.Widest = column.Widest.Substring(0, MaximumWidth); }
            }
        }

        // Treats texts as numbers if the whole column can be read as numbers, as in CSV files. Returns true for numeric columns.
        private bool ConvertNumbers(int column)
        {
            object[] numbers = new object[rows.Count];
            bool any = false;
            for (int i = 0; i < numbers.Length; i++)
            {
                object key = rows[i].Keys[column];
                string text = key as string;
                double number;
                if (text != null && Double.TryParse(text, NumberText, CultureInfo.CurrentCulture, out number)) { key = number; }
                if (key != null && !(key is double)) { return false; }
                any |= key != null;
                numbers[i] = key;
            }
            for (int i = 0; i < numbers.Length; i++) { rows[i].Keys[column] = numbers[i]; }
            return any;
        }

        // Estimates the width in the unit of narrow characters. East Asian characters are twice as wide.
        private static int Width(string text)
        {
            int width = 0;
            foreach (char c in text)
            {
                width += c >= '\u2E80' ? 2 : 1;
                if (width >= MaximumWidth) { break; }
            }
            return width;
        }

        // A property or a script block that fails leaves the cell empty, as in Format-Table.
        private static object Read(PSObject source, string property)
        {
            PSPropertyInfo info = source.Properties[property];
            try { return info == null ? null : info.Value; }
            catch (PipelineStoppedException) { throw; }
            catch (Exception) { return null; }
        }

        private static object Run(ScriptBlock script, object source)
        {
            try { return TkApp.InvokeScript(script, null, new object[] { source }); }
            catch (PipelineStoppedException) { throw; }
            catch (Exception) { return null; }
        }

        private static string ToText(object value)
        {
            string text;
            try { text = ToText(value, true); }
            catch (PipelineStoppedException) { throw; }
            catch (Exception) { return ""; }
            if (text.IndexOf('\x1b') >= 0) { text = escapeSequence.Replace(text, ""); }
            return lineBreak.Replace(text, " ");
        }

        private static string ToText(object value, bool expand)
        {
            object raw = TkApp.Unwrap(value);
            if (raw == null) { return ""; }
            string text = raw as string;
            if (text != null) { return text; }
            if (raw is DictionaryEntry)
            {
                DictionaryEntry entry = (DictionaryEntry)raw;
                return ToText(entry.Key, false) + "=" + ToText(entry.Value, false);
            }
            IEnumerable items = !expand ? null : raw as IDictionary ?? LanguagePrimitives.GetEnumerable(raw);
            if (items == null)
            {
                IFormattable formattable = raw as IFormattable;
                return (formattable != null ? formattable.ToString(null, CultureInfo.CurrentCulture) : value.ToString()) ?? "";
            }
            // Same format and limit as Format-Table: {a, b, c, d...}
            StringBuilder builder = new StringBuilder("{");
            int count = 0;
            foreach (object item in items)
            {
                if (count == 4) { builder.Append("..."); break; }
                if (count++ > 0) { builder.Append(", "); }
                builder.Append(ToText(item, false));
            }
            return builder.Append('}').ToString();
        }

        private static object ToKey(object value, string text)
        {
            object raw = TkApp.Unwrap(value);
            if (raw == null || text.Length == 0) { return null; }
            if (raw is DateTime || raw is DateTimeOffset || raw is TimeSpan || raw is Version) { return raw; }
            TypeCode code = Type.GetTypeCode(raw.GetType());
            // The type code of an enum is the one of its underlying number.
            if (raw is Enum || code < TypeCode.SByte || code > TypeCode.Decimal) { return text; }
            return Convert.ToDouble(raw, CultureInfo.InvariantCulture);
        }

        // ---- Filtering and sorting --------------------------------------------------

        // Returns the rows that contain all words of the filter. "column:word" only searches one column,
        // and quotes keep spaces together. A negative sortColumn keeps the original order.
        public int[] Find(string filter, int sortColumn, bool descending)
        {
            List<KeyValuePair<int, string>> terms = new List<KeyValuePair<int, string>>();
            foreach (Match match in word.Matches(filter ?? ""))
            {
                string term = match.Value;
                int column = -1;
                Match parts = columnWord.Match(term);
                if (parts.Success)
                {
                    string name = parts.Groups[1].Value.Trim('"');
                    column = columns.FindIndex(delegate(GridColumn item) { return name.Equals(item.Name, StringComparison.OrdinalIgnoreCase); });
                    if (column >= 0) { term = parts.Groups[2].Value; }
                }
                term = term.Replace("\"", "");
                if (term.Length > 0) { terms.Add(new KeyValuePair<int, string>(column, term)); }
            }

            List<int> found = new List<int>();
            for (int i = 0; i < rows.Count; i++) { if (Matches(rows[i], terms)) { found.Add(i); } }
            if (sortColumn >= 0)
            {
                found.Sort(delegate(int a, int b)
                {
                    int order = Compare(rows[a].Keys[sortColumn], rows[b].Keys[sortColumn]);
                    // Keep the original order of equal values.
                    return order == 0 ? a - b : descending ? -order : order;
                });
            }
            return found.ToArray();
        }

        private static bool Matches(Row row, List<KeyValuePair<int, string>> terms)
        {
            foreach (KeyValuePair<int, string> term in terms)
            {
                bool found = false;
                for (int i = 0; i < row.Text.Length && !found; i++)
                {
                    found = (term.Key < 0 || term.Key == i) && row.Text[i].IndexOf(term.Value, StringComparison.OrdinalIgnoreCase) >= 0;
                }
                if (!found) { return false; }
            }
            return true;
        }

        private static int Compare(object a, object b)
        {
            if (a == null || b == null) { return (a == null ? 0 : 1) - (b == null ? 0 : 1); }
            if (a.GetType() != b.GetType()) { return String.CompareOrdinal(a.GetType().Name, b.GetType().Name); }
            string text = a as string;
            return text != null ? String.Compare(text, (string)b, StringComparison.CurrentCultureIgnoreCase) : ((IComparable)a).CompareTo(b);
        }

        // ---- Output -----------------------------------------------------------------

        // Returns a flat list of row numbers and cells for Tk. Drawing very long texts is slow, so they are cut off.
        public object[] ToList()
        {
            object[] list = new object[rows.Count * 2];
            for (int i = 0; i < rows.Count; i++)
            {
                list[i * 2] = i;
                list[i * 2 + 1] = Array.ConvertAll<string, string>(rows[i].Text,
                    delegate(string text) { return text.Length > MaximumLength ? text.Substring(0, MaximumLength) + "..." : text; });
            }
            return list;
        }

        // Returns rows as text separated by tabs, including the column names. Spreadsheets can paste it.
        public string ToClipboardText(int[] selectedRows, int[] selectedColumns)
        {
            StringBuilder builder = new StringBuilder();
            builder.Append(String.Join("\t", Array.ConvertAll<int, string>(selectedColumns, delegate(int column) { return columns[column].Name; })));
            foreach (int row in selectedRows)
            {
                string[] text = rows[row].Text;
                builder.Append('\n').Append(String.Join("\t", Array.ConvertAll<int, string>(selectedColumns, delegate(int column) { return text[column]; })));
            }
            return builder.ToString();
        }
    }
}
