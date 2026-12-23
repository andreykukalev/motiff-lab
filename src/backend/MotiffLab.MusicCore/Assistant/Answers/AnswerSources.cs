using System.Text.RegularExpressions;

namespace MotiffLab.MusicCore.Assistant.Answers;

/// <summary>The source marks of an answer's markup: their names in both languages, and where a line carries one.</summary>
internal static partial class AnswerSources
{
    /// <summary>The mark of an answer that states nothing of the music: a question back, a place too long.</summary>
    public const string Plain = "plain";

    private static readonly Dictionary<string, AnswerSource> s_names = new(StringComparer.OrdinalIgnoreCase)
    {
        ["notes"] = AnswerSource.Notes,
        ["from the notes"] = AnswerSource.Notes,
        ["из нот"] = AnswerSource.Notes,
        ["ноты"] = AnswerSource.Notes,
        ["reading"] = AnswerSource.Reading,
        ["my reading"] = AnswerSource.Reading,
        ["прочтение"] = AnswerSource.Reading,
        ["knowledge"] = AnswerSource.Knowledge,
        ["general knowledge"] = AnswerSource.Knowledge,
        ["общие знания"] = AnswerSource.Knowledge,
    };

    /// <summary>
    /// Every mark of <paramref name="line"/>, taken off it: {notes} and {notes, reading} wherever they stand; at its end also
    /// one in round or square brackets, and one nobody knows ({facts}), which names none. These two only where a mark is
    /// expected: at the end of a sentence «звуки {до, ми, соль}» and «вкладка (ноты)» are the model's words.
    /// </summary>
    /// <param name="isPlace">Whether the line is a heading, where a mark is expected; a line that is only a mark is such a place too.</param>
    /// <returns>The line without the marks, and what they name together; null when it carries none.</returns>
    public static (string Line, SourceMark? Mark) Take(string line, bool isPlace)
    {
        SourceMark? marks = null;
        string words = Braced().Replace(line, braced =>
        {
            SourceMark mark = Read(braced.Groups["names"].Value, out bool known);
            marks = known ? mark.With(marks) : marks;
            return known ? "" : braced.Value;
        }).Trim();
        Match found = Trailing().Match(words);
        if (!found.Success || !(isPlace || found.Index == 0))
        {
            return (words, marks);
        }

        SourceMark last = Read(found.Groups["names"].Value, out bool all);
        bool some = all || (found.Value.StartsWith('{') && last.Sources.Count > 0);
        bool taken = some || (found.Value.StartsWith('{') && Unknown().IsMatch(found.Groups["names"].Value));
        return (taken ? words[..found.Index].TrimEnd() : words, some ? last.With(marks) : marks);
    }

    /// <summary>The mark that is the whole line, in brackets or not, a label before it or not: «Источник: общие знания»; null for any other line.</summary>
    public static SourceMark? Line(string line)
    {
        Match label = Label().Match(line);
        SourceMark mark = Read(label.Success ? line[label.Length..] : line, out bool known);
        return known ? mark : null;
    }

    private static SourceMark Read(string names, out bool known)
    {
        string[] words = [.. Separators().Split(names).Select(static word => word.Trim(" .«»\"*{}()[]".ToCharArray())).Where(static word => word.Length > 0)];
        bool plain = words.Contains(Plain, StringComparer.OrdinalIgnoreCase);
        AnswerSource[] sources = [.. words.Where(s_names.ContainsKey).Select(static word => s_names[word]).Distinct().Order()];
        known = words.Length > 0 && words.All(static word => s_names.ContainsKey(word) || word.Equals(Plain, StringComparison.OrdinalIgnoreCase));
        return new SourceMark(sources, plain && sources.Length == 0);
    }

    /// <summary>A mark in braces, with the comma to the next one or the point that ends the line after it.</summary>
    [GeneratedRegex(@"(?<!\s)\s*\{(?<names>[^{}\n]{1,80})\}(?:\s*[,;](?=\s*\{)|[.:]\s*$)?", RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex Braced();

    [GeneratedRegex(@"(?:\{(?<names>[^{}\n]{1,80})\}|\((?<names>[^()\n]{1,80})\)|(?<!\[)\[(?<names>[^\[\]\n]{1,80})\](?!\]))[.:]?\s*$", RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex Trailing();

    /// <summary>A mark of the model's own making: one word like the real ones, never a list of notes.</summary>
    [GeneratedRegex(@"^\s*[A-Za-z]{4,}\s*$", RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex Unknown();

    [GeneratedRegex(@"^(?:источники?|sources?)\s*:\s*", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex Label();

    [GeneratedRegex(@"[,;+/·|]|\s(?:и|and)\s", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex Separators();
}

/// <summary>A source mark: the sources it names, or that there is nothing to source.</summary>
internal sealed record SourceMark(IReadOnlyList<AnswerSource> Sources, bool Plain)
{
    /// <summary>Both marks as one: every source either names; a source named beside {plain} stands.</summary>
    public SourceMark With(SourceMark? other)
    {
        AnswerSource[] sources = [.. Sources.Concat(other?.Sources ?? []).Distinct().Order()];
        return new SourceMark(sources, sources.Length == 0);
    }
}