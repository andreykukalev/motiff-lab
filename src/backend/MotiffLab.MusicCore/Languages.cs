namespace MotiffLab.MusicCore;

/// <summary>The languages music-core has all its texts in (0052); a new one is its files, its tag here and its rule in <see cref="PluralRules"/>.</summary>
public enum TextLanguage
{
    English,
    Russian,
}

/// <summary>A language by its tag (BCP 47), as the app, the API and the names of the translation files write it.</summary>
public static class Languages
{
    private static readonly string[] s_tags = ["en", "ru"];

    /// <summary>The tags of the languages offered, English first.</summary>
    public static IReadOnlyList<string> Tags => s_tags;

    public static string Tag(this TextLanguage language) => s_tags[(int)language];

    /// <summary>The language of a tag such as "ru" or "en-GB"; English for none and for one whose texts are not there.</summary>
    public static TextLanguage Of(string? tag) =>
        (TextLanguage)Math.Max(0, Array.FindIndex(s_tags, known => tag is not null && known.Equals(tag.Split('-', '_')[0], StringComparison.OrdinalIgnoreCase)));
}