namespace MotiffLab.MusicCore.Assistant.Answers;

/// <summary>Whether words an answer writes are a name the app gives, in any grammatical case: «квинтового круга» is «квинтовый круг».</summary>
internal static class WordForms
{
    /// <summary>Whether <paramref name="label"/> is <paramref name="name"/>: as many words, each a form of the name's word.</summary>
    public static bool Is(string label, string name)
    {
        string[] words = Tokens(label);
        string[] named = Tokens(name);
        return words.Length == named.Length && StartsWith(words, named);
    }

    /// <summary>Whether <paramref name="label"/> has <paramref name="name"/> in it: «в тональности ля минора» has «ля минор».</summary>
    public static bool Has(string label, string name)
    {
        string[] words = Tokens(label);
        string[] named = Tokens(name);
        return named.Length > 0 && Enumerable.Range(0, words.Length).Any(at => StartsWith(words[at..], named));
    }

    private static bool StartsWith(string[] words, string[] name) => words.Length >= name.Length && words.Zip(name).All(static pair => IsFormOf(pair.First, pair.Second));

    /// <summary>Whether the word starts with the letters the name's word keeps in every case: all but the last two of a long word, all but the last of a short one; a word of three letters is only itself.</summary>
    private static bool IsFormOf(string word, string name) =>
        name.Length < 4 ? word == name : word.StartsWith(name.Length >= 6 ? name[..^2] : name[..^1], StringComparison.Ordinal);

    private static string[] Tokens(string text) =>
        text.ToLowerInvariant().Replace('ё', 'е').Split([' ', '-', '\u00a0', ',', '.', '(', ')', '«', '»', '"'], StringSplitOptions.RemoveEmptyEntries);
}