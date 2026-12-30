// Localized messages. The texts live in <culture>\PSTkUI.Messages.psd1 and are registered by PSTkUI.psm1.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;

namespace PSTkUI
{
    public static class Messages
    {
        private const string FallbackCulture = "en-US";
        private static readonly Dictionary<string, IDictionary> tables = new Dictionary<string, IDictionary>(StringComparer.OrdinalIgnoreCase);

        public static string[] Cultures
        {
            get
            {
                lock (tables)
                {
                    string[] names = new string[tables.Count];
                    tables.Keys.CopyTo(names, 0);
                    return names;
                }
            }
        }

        public static void Register(string culture, IDictionary table)
        {
            lock (tables) { tables[culture] = table; }
        }

        // The language is resolved on every call, so changing CurrentUICulture takes effect immediately.
        public static string Get(string key, params object[] arguments)
        {
            string format = Find(key) ?? key;
            return arguments.Length == 0 ? format : String.Format(CultureInfo.CurrentCulture, format, arguments);
        }

        // Exact culture first, then any region of the same language ("ja" or "en-GB"), then English.
        private static string Find(string key)
        {
            CultureInfo current = CultureInfo.CurrentUICulture;
            lock (tables)
            {
                string text = Lookup(current.Name, key);
                if (text != null) { return text; }
                foreach (string name in tables.Keys)
                {
                    if (name.Split('-')[0].Equals(current.TwoLetterISOLanguageName, StringComparison.OrdinalIgnoreCase))
                    {
                        text = Lookup(name, key);
                        if (text != null) { return text; }
                    }
                }
                return Lookup(FallbackCulture, key);
            }
        }

        private static string Lookup(string culture, string key)
        {
            IDictionary table;
            return tables.TryGetValue(culture, out table) ? table[key] as string : null;
        }
    }
}
