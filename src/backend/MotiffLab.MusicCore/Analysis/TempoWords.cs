namespace MotiffLab.MusicCore.Analysis;

/// <summary>The words a score says a tempo by, in the languages scores are written in. «rit.», «accel.» and «a tempo» are none: they lead away from a tempo and back.</summary>
internal static class TempoWords
{
    private static readonly string[] s_words =
    [
        "allegro", "allegretto", "andante", "andantino", "adagio", "adagietto", "largo", "larghetto", "lento", "grave", "presto",
        "prestissimo", "vivace", "vivo", "moderato", "maestoso", "tempo i", "tempo primo", "tempo di", "moto", "mosso",
        "langsam", "mäßig", "mässig", "lebhaft", "schnell", "rasch", "lent", "modéré", "vif", "медленно", "умеренно", "оживлённо", "скоро", "быстро",
    ];

    /// <summary>Whether <paramref name="heading"/> starts with one, as a movement's heading does.</summary>
    public static bool Start(string heading) => s_words.Any(word => At(heading, 0, word));

    /// <summary>Whether <paramref name="text"/> has one: «Poco moto», «Molto allegro».</summary>
    public static bool Are(string text) => s_words.Any(word =>
    {
        for (int at = text.IndexOf(word, StringComparison.OrdinalIgnoreCase); at >= 0; at = text.IndexOf(word, at + 1, StringComparison.OrdinalIgnoreCase))
        {
            if ((at == 0 || !char.IsLetter(text[at - 1])) && At(text, at, word))
            {
                return true;
            }
        }

        return false;
    });

    /// <summary>Whether <paramref name="text"/> has the whole <paramref name="word"/> at <paramref name="index"/>.</summary>
    public static bool At(string text, int index, string word) =>
        string.Compare(text, index, word, 0, word.Length, StringComparison.OrdinalIgnoreCase) == 0 && (text.Length == index + word.Length || !char.IsLetter(text[index + word.Length]));
}