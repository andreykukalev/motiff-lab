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
    /// brackets where every word in them is a source's name. A mark in braces nobody knows is taken off too, naming none.
    /// </summary>
    /// <returns>The line without the mark, and the mark; null when it carries none.</returns>
    public static (string Line, SourceMark? Mark) Take(string line)
    {
        Match found = Trailing().Match(line);
        if (!found.Success)
        {
            return (line, null);
        }

        SourceMark mark = Read(found.Groups["names"].Value, out bool known);
        return known || found.Value.TrimStart().StartsWith('{') ? (line[..found.Index].TrimEnd(), mark) : (line, null);
    }

    /// <summary>The mark that is the whole line without brackets, a label before it or not: «Источник: общие знания»; null for any other line.</summary>
    public static SourceMark? Line(string line)
    {
        Match label = Label().Match(line);
        SourceMark mark = Read(label.Success ? line[label.Length..] : line, out bool known);
        return known ? mark : null;
    }

    private static SourceMark Read(string names, out bool known)
    {
        string[] words = [.. Separators().Split(names).Select(static word => word.Trim(' ', '.', '«', '»', '"', '*')).Where(static word => word.Length > 0)];
        bool plain = words.Contains(Plain, StringComparer.OrdinalIgnoreCase);
        AnswerSource[] sources = [.. words.Where(s_names.ContainsKey).Select(static word => s_names[word]).Distinct().Order()];
        known = words.Length > 0 && words.All(static word => s_names.ContainsKey(word) || word.Equals(Plain, StringComparison.OrdinalIgnoreCase));
        return new SourceMark(sources, plain && sources.Length == 0);
    }

    [GeneratedRegex(@"\s*(?:\{(?<names>[^{}\n]{1,80})\}|\((?<names>[^()\n]{1,80})\)|(?<!\[)\[(?<names>[^\[\]\n]{1,80})\](?!\]))[.:]?\s*$", RegexOptions.CultureInvariant, 100)]
    private static partial Regex Trailing();

    [GeneratedRegex(@"^(?:источники?|sources?)\s*:\s*", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, 100)]
    private static partial Regex Label();

    [GeneratedRegex(@"[,;+/·|]|\s(?:и|and)\s", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, 100)]
    private static partial Regex Separators();
}

/// <summary>A source mark as written: the sources it names, none for one nobody knows, or that there is nothing to source.</summary>
internal sealed record SourceMark(IReadOnlyList<AnswerSource> Sources, bool Plain);