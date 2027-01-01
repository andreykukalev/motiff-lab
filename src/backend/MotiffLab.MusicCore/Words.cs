namespace MotiffLab.MusicCore;

/// <summary>The languages music-core writes its sentences in.</summary>
public enum TextLanguage
{
    English,
    Russian,
}

/// <summary>
/// The language a fact, a basis or a place label is written in; with <c>Words.Music.cs</c>, the one module of the words every
/// analysis sentence shares (W1.8, D14). Every sentence is a text of a translation file per language (0052), written by
/// <see cref="Say"/> with its values, so the numbers, cases and plurals agree; the UI shows the text as it comes.
/// </summary>
/// <remarks>
/// The default is English, so a caller that names no language gets the text the tests and the AI
/// digest read. Russian terms follow decision record 0013 (§7): такт, доля, мотив, фраза; the claim
/// kinds are обнаружено, предположено. Notes are named as the musician chose, letters by default and
/// never with an octave ("E", «ми»); key names are words in either case ("ля минор").
/// </remarks>
/// <param name="Notes">How the sentences name notes (<see cref="NotesSetting"/>).</param>
public readonly partial record struct Words(TextLanguage Language, NoteNaming Notes = NoteNaming.Letters)
{
    /// <summary>The setting that chooses the naming (SettingsCatalogue), everywhere at once: "letters", the default, or "syllables".</summary>
    internal const string NotesSetting = "notes.naming";

    public static Words English { get; } = new(TextLanguage.English);

    public static Words Russian { get; } = new(TextLanguage.Russian);

    /// <summary>The words for a language tag such as "ru" or "en-GB"; any tag but Russian gives English. Notes are named as <paramref name="naming"/>, a value of <see cref="NotesSetting"/>, asks.</summary>
    public static Words For(string? languageTag, string? naming = null)
    {
        TextLanguage language = languageTag is not null && languageTag.StartsWith("ru", StringComparison.OrdinalIgnoreCase) ? TextLanguage.Russian : TextLanguage.English;
        return new Words(language, NamingOf(naming, language));
    }

    /// <summary>The naming a value of <see cref="NotesSetting"/> stands for: "syllables", written as the language writes them, else letters.</summary>
    internal static NoteNaming NamingOf(string? value, TextLanguage language) => value != "syllables"
        ? NoteNaming.Letters
        : language == TextLanguage.Russian ? NoteNaming.Syllables : NoteNaming.LatinSyllables;

    /// <summary>The sentence under <paramref name="key"/> of the translation files (0052) in this language.</summary>
    internal string Say(string key) => Messages.Say(key, Language, []);

    /// <summary>The sentence under <paramref name="key"/> with the values it names.</summary>
    internal string Say(string key, params ReadOnlySpan<(string Name, MessageValue Value)> values) => Messages.Say(key, Language, values);

    /// <summary>A number to a tenth for a sentence that counts by it: «1,3 атаки», "1.3 onsets".</summary>
    internal MessageValue Tenths(decimal value) => MessageValue.Of(value, Decimal(value));

    /// <summary>A number to a tenth as the language writes it: "92.3"; "92,3".</summary>
    public string Decimal(decimal value) =>
        value.ToString("0.#", System.Globalization.CultureInfo.InvariantCulture).Replace(".", Say("words.decimalSeparator"), StringComparison.Ordinal);

    /// <summary>"a", "a and b", "a, b and c"; "a, b и c"; with <paramref name="or"/>, "a, b or c"; "a, b или c".</summary>
    public string Joined(IReadOnlyList<string> items, bool or = false)
    {
        ArgumentNullException.ThrowIfNull(items);
        string before = string.Join(", ", items.Take(items.Count - 1));
        return items.Count == 1 ? items[0] : or ? Say("words.or", ("items", before), ("last", items[^1])) : Say("words.and", ("items", before), ("last", items[^1]));
    }

    /// <summary>"once", "twice", "3 times"; "1 раз", "2 раза", "5 раз".</summary>
    public string Times(int count) => Say("words.times", ("count", count));

    /// <summary>
    /// Each item once, in the order it first comes; when any of them comes more than once, each with how often: "A 3 times
    /// and B once"; "A 3 раза и B один раз". Otherwise the items alone: "A and B".
    /// </summary>
    public string[] Tallied(IEnumerable<string> items)
    {
        IGrouping<string, string>[] groups = [.. items.GroupBy(item => item, StringComparer.Ordinal)];
        bool counted = groups.Any(group => group.Count() > 1);
        Words words = this;
        return [.. groups.Select(group => counted ? words.Say("words.tallied", ("item", group.Key), ("count", group.Count())) : group.Key)];
    }

    /// <summary>The letters a part of a phrase and an inserted bar are named by, in order: "a", "b"; «а», «б», without the letters that read as another.</summary>
    internal string Letters => Say("words.letters");

    /// <summary>The text with its first letter in capitals.</summary>
    public static string Capitalize(string text) => text.Length == 0 ? text : char.ToUpperInvariant(text[0]) + text[1..];
}