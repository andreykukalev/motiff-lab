namespace MotiffLab.MusicCore;

/// <summary>
/// Which form of a noun goes with a number, by language: the cardinal rules of the Unicode CLDR
/// (https://www.unicode.org/cldr/charts/latest/supplemental/language_plural_rules.html), with its names for the forms.
/// </summary>
internal static class PluralRules
{
    /// <summary>The forms of whole numbers in the language, for the check of the translations; a fraction takes "other".</summary>
    public static IReadOnlyList<string> Forms(TextLanguage language) => language switch
    {
        TextLanguage.Russian => ["one", "few", "many"],
        _ => ["one", "other"],
    };

    /// <summary>The form for a number: in Russian "one" for 1, 21, "few" for 2–4, 22–24, "many" for 0, 5–20 and "other" for a fraction.</summary>
    public static string FormOf(decimal number, TextLanguage language)
    {
        decimal size = Math.Abs(number);
        if (language != TextLanguage.Russian)
        {
            return size == 1 ? "one" : "other";
        }

        if (size != decimal.Truncate(size))
        {
            return "other";
        }

        int tens = (int)(size % 100);
        return (tens % 10) switch
        {
            _ when tens is >= 11 and <= 14 => "many",
            1 => "one",
            >= 2 and <= 4 => "few",
            _ => "many",
        };
    }
}