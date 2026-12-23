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
    /// The mark that <paramref name="line"/> ends with, taken off it: {notes}, {notes, reading}, and in round or square
    /// brackets where every word in them is a source's name. At the end of a sentence only a known mark in braces is one:
    /// «звуки {до, ми, соль}» and «вкладка (ноты)» are the model's words. One nobody knows ({facts}) is taken off, naming none.
    /// </summary>
    /// <param name="isPlace">Whether the line is a heading, where a mark is expected; a line that is only a mark is such a place too.</param>
    /// <returns>The line without the mark, and the mark; null when it carries none.</returns>
    public static (string Line, SourceMark? Mark) Take(string line, bool isPlace)
    {
        Match found = Trailing().Match(line);
        if (!found.Success)
        {
            return (line, null);
        }

        SourceMark mark = Read(found.Groups["names"].Value, out bool known);
        bool braces = found.Value.StartsWith('{');
        bool expected = isPlace || found.Index == 0;
        bool some = known || mark.Sources.Count > 0;
        bool taken = known ? braces || expected : braces && expected && (some || Unknown().IsMatch(found.Groups["names"].Value));
        return taken ? (line[..found.Index].TrimEnd(), some ? mark : null) : (line, null);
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

    [GeneratedRegex(@"(?:\{(?<names>[^{}\n]{1,80})\}|\((?<names>[^()\n]{1,80})\)|(?<!\[)\[(?<names>[^\[\]\n]{1,80})\](?!\]))[.:]?\s*$", RegexOptions.CultureInvariant, 100)]
    private static partial Regex Trailing();

    /// <summary>A mark of the model's own making: one word like the real ones, never a list of notes.</summary>
    [GeneratedRegex(@"^\s*[A-Za-z]{4,}\s*$", RegexOptions.CultureInvariant, 100)]
    private static partial Regex Unknown();

    [GeneratedRegex(@"^(?:источники?|sources?)\s*:\s*", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, 100)]
    private static partial Regex Label();

    [GeneratedRegex(@"[,;+/·|]|\s(?:и|and)\s", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, 100)]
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