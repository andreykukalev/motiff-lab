using System.Text.RegularExpressions;

namespace MotiffLab.MusicCore.Assistant.Answers;

/// <summary>A paragraph or a table as the model wrote it, its links not yet read.</summary>
internal abstract record MarkedBlock;

internal sealed record MarkedText(string Text) : MarkedBlock;

/// <summary>The table's rows of cells, the head first.</summary>
internal sealed record MarkedTable(IReadOnlyList<IReadOnlyList<string>> Rows) : MarkedBlock;

/// <summary>What stands under one heading, or before the first one.</summary>
internal sealed class MarkedPart(string heading)
{
    public string Heading { get; } = heading;

    /// <summary>Every source the marks in the part name; null when there is none.</summary>
    public SourceMark? Mark { get; private set; }

    public List<MarkedBlock> Blocks { get; } = [];

    /// <summary>The kind of [[undetermined:chord]] in the part; null without one.</summary>
    public string? Undetermined { get; set; }

    /// <summary>Whether [[compare]] stands in the part.</summary>
    public bool Compares { get; set; }

    /// <summary>Adds a mark to those the part has: none replaces another, so a weaker source is never lost behind a stronger one.</summary>
    public void AddMark(SourceMark? mark) => Mark = mark?.With(Mark) ?? Mark;
}

/// <summary>
/// The answer's markup read into its opening and parts (docs/assistant-answer.md, "What the model writes"). It is read
/// loosely: a small model marks up badly, and a mark it gets wrong costs the mark, never the text. Nothing is judged here:
/// links, sources and places are checked by <see cref="AnswerCheck"/>, which also tells whether a heading says anything: one
/// that does not begins no part, so what stands under it belongs to the part above.
/// </summary>
internal sealed partial class AnswerMarkup
{
    /// <summary>The longest bold line read as a heading, in characters; a longer one is a sentence in bold.</summary>
    private const int LongestBoldHeading = 80;

    /// <summary>
    /// The longest an answer's pattern may run, in milliseconds. Each takes a few on the longest answer; the limit counts
    /// the clock, not the work, so a short one would lose an answer whenever the server is busy.
    /// </summary>
    internal const int PatternLimit = 2000;

    private readonly Func<string, bool> _says;
    private readonly List<string> _paragraph = [];
    private readonly List<IReadOnlyList<string>> _table = [];
    private MarkedPart _part = new("");
    private bool _openingLacksComposer;
    private bool _openingIsDone;

    private AnswerMarkup(Func<string, bool> says)
    {
        _says = says;
        Opening = _part;
    }

    /// <summary>Whether a heading stands after all that is read here: a part follows it, whatever comes under that heading.</summary>
    public bool GoesOn { get; private set; }

    /// <summary>What stands before the first heading.</summary>
    public MarkedPart Opening { get; }

    public List<MarkedPart> Parts { get; } = [];

    /// <summary>Whether a line starts with [[offSubject]]; in the middle of one it is a name the model quotes.</summary>
    public bool OffSubject { get; private set; }

    /// <summary>Whether a line starts with [[done]]; in the middle of one it is quoted words.</summary>
    public bool Done { get; private set; }

    /// <summary>Whether [[noComposer]] stands anywhere.</summary>
    public bool NoComposer { get; private set; }

    /// <param name="says">Whether a heading's words say anything (<see cref="AnswerGround.Says"/>).</param>
    /// <param name="goesOn">Whether <paramref name="text"/> is what was shown of an answer that goes on.</param>
    public static AnswerMarkup Read(string text, Func<string, bool> says, bool goesOn = false)
    {
        var markup = new AnswerMarkup(says) { GoesOn = goesOn };
        string[] lines = text.ReplaceLineEndings("\n").Split('\n');
        for (int index = 0; index < lines.Length; index++)
        {
            markup.Line(lines[index].Trim(), index + 1 < lines.Length ? lines[index + 1].Trim() : "");
        }

        markup.EndBlock();
        return markup;
    }

    /// <summary>
    /// What of an answer still being written no later word can change: the paragraphs and tables that have ended, and the
    /// parts after which another heading stands. A part's marks may come on its last line, so one still open is left out.
    /// </summary>
    public static AnswerMarkup ReadSettled(string text, Func<string, bool> says)
    {
        var markup = new AnswerMarkup(says);
        string[] lines = [.. text.ReplaceLineEndings("\n").Split('\n').SkipLast(1).Select(static line => line.Trim())];
        for (int index = 0; index < lines.Length; index++)
        {
            bool last = index + 1 == lines.Length;
            if (last && lines[index].Contains('|', StringComparison.Ordinal))
            {
                // Whether it is the head of a table is told by the line after it.
                break;
            }

            markup.Line(lines[index], last ? "" : lines[index + 1]);
        }

        if (markup.Parts.Count > 0)
        {
            markup.GoesOn = true;
            markup.Parts.RemoveAt(markup.Parts.Count - 1);

            // The app's lines for these stand above the parts: named under one of them, they wait for the end.
            markup.NoComposer = markup._openingLacksComposer;
            markup.Done = markup._openingIsDone;
        }

        return markup;
    }

    /// <summary>The cells of a table's line, split at the bars outside its links.</summary>
    internal static IReadOnlyList<string> Cells(string line)
    {
        string inner = line.Trim();
        inner = inner.StartsWith('|') ? inner[1..] : inner;
        inner = inner.EndsWith('|') ? inner[..^1] : inner;
        return [.. CellBars().Split(inner).Select(static cell => cell.Trim())];
    }

    private void Line(string written, string next)
    {
        string line = Plain(Marks(written));
        if (line.Length == 0 || Rule().IsMatch(line))
        {
            // A line that held only a mark ends nothing: the table or the paragraph around it may go on.
            if (written.Length == 0 || line.Length > 0)
            {
                EndBlock();
            }
        }
        else if (IsRow(line, next))
        {
            EndParagraph();
            (string row, SourceMark? mark) = AnswerSources.Take(line, isPlace: false);
            _part.AddMark(mark);
            _table.Add(Cells(row));
        }
        else if (HeadingOf(written, line) is { } heading)
        {
            EndBlock();
            (string words, SourceMark? mark) = AnswerSources.Take(heading, isPlace: true);
            if (_says(words))
            {
                _part = new MarkedPart(words);
                Parts.Add(_part);
                mark ??= AnswerSources.Line(words);
            }

            _part.AddMark(mark);
        }
        else
        {
            Words(line);
        }
    }

    /// <summary>A line of a paragraph, or a source mark of its own.</summary>
    private void Words(string line)
    {
        EndTable();
        (string words, SourceMark? mark) = AnswerSources.Line(line) is { } alone ? ("", alone) : AnswerSources.Take(line, isPlace: false);
        _part.AddMark(mark);
        Match item = Item().Match(words);
        if (item.Success)
        {
            // Each point of a list is a paragraph of its own; a numbered one keeps its number.
            EndParagraph();
            words = item.Groups["bullet"].Success ? words[item.Length..] : words;
        }

        if (words.Length > 0)
        {
            _paragraph.Add(words);
        }
    }

    /// <summary>The line without the marks that stand for the app's own words, which are kept.</summary>
    private string Marks(string line) => Mark().Replace(line, mark =>
    {
        switch (mark.Groups["name"].Value.ToLowerInvariant())
        {
            case "offsubject":
                OffSubject |= mark.Index == 0;
                break;
            case "done":
                Done |= mark.Index == 0;
                _openingIsDone |= mark.Index == 0 && _part == Opening;
                break;
            case "nocomposer":
                NoComposer = true;
                _openingLacksComposer |= _part == Opening;
                break;
            case "compare":
                _part.Compares = true;
                break;
            default:
                _part.Undetermined ??= mark.Groups["kind"].Value.Trim().ToLowerInvariant();
                break;
        }

        return "";
    }).Trim();

    /// <summary>A heading's words: a line after #, or, once the answer has begun, a short line all in bold.</summary>
    private string? HeadingOf(string written, string line)
    {
        if (Heading().Match(line) is { Success: true } heading)
        {
            string words = heading.Groups["words"].Value;
            string open = words.TrimEnd('#');
            return open.Length == 0 || char.IsWhiteSpace(open[^1]) ? open.TrimEnd() : words;
        }

        bool begun = _paragraph.Count > 0 || Opening.Blocks.Count > 0 || Parts.Count > 0;
        return begun && line.Length <= LongestBoldHeading && Bold().IsMatch(written) ? line : null;
    }

    private bool IsRow(string line, string next) =>
        line.StartsWith('|') || (Cells(line).Count > 1 && (_table.Count > 0 || IsSeparator(Cells(next))));

    private static bool IsSeparator(IReadOnlyList<string> cells) => cells.All(static cell => Separator().IsMatch(cell));

    private void EndBlock()
    {
        EndParagraph();
        EndTable();
    }

    private void EndParagraph()
    {
        if (_paragraph.Count > 0)
        {
            _part.Blocks.Add(new MarkedText(string.Join(' ', _paragraph)));
            _paragraph.Clear();
        }
    }

    private void EndTable()
    {
        IReadOnlyList<string>[] rows = [.. _table.Where(static row => !IsSeparator(row) && row.Any(static cell => cell.Length > 0))];
        _table.Clear();
        if (rows.Length > 1)
        {
            _part.Blocks.Add(new MarkedTable(rows));
        }
        else if (rows.Length == 1)
        {
            _part.Blocks.Add(new MarkedText(string.Join(", ", rows[0].Where(static cell => cell.Length > 0))));
        }
    }

    /// <summary>The line without what only decorates it: bold and italic, code, quotes, a link's address.</summary>
    private static string Plain(string line)
    {
        // A bar inside a table's link comes escaped, as Markdown wants it.
        string plain = Fence().Replace(line, "").Replace("\\|", "|", StringComparison.Ordinal);
        plain = Quote().Replace(plain, "");
        try
        {
            plain = Address().Replace(plain, "$1");
            plain = Strong().Replace(plain, "$2");
            plain = Emphasis().Replace(plain, "$1");
        }
        catch (RegexMatchTimeoutException)
        {
            // Hundreds of asterisks that close nothing: the line keeps them, and the answer is not lost for them.
        }

        return plain.Replace("`", "", StringComparison.Ordinal).Trim();
    }

    [GeneratedRegex(@"\[\[\s*(?:(?<name>offSubject|done|noComposer|compare)|(?<name>undetermined)\s*:\s*(?<kind>[A-Za-z]{1,20}))\s*\]\]", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, PatternLimit)]
    private static partial Regex Mark();

    /// <summary>The # that open and close a heading stand apart from its words: «D#» and «#5» are notes. It may have no words.</summary>
    [GeneratedRegex(@"^#{1,6}(?:\s+(?<words>\S.*))?$", RegexOptions.CultureInvariant, PatternLimit)]
    private static partial Regex Heading();

    /// <summary>A whole line in bold, source marks after it or in it.</summary>
    [GeneratedRegex(@"^(\*\*|__)(?:(?!\1).)+\1\s*:?\s*(?:[{(\[][^{}()\[\]]*[})\]][\s,]*)*$", RegexOptions.CultureInvariant, PatternLimit)]
    private static partial Regex Bold();

    [GeneratedRegex(@"^(?:(?<bullet>[-*•+])|\d{1,2}[.)])\s+(?=\S)", RegexOptions.CultureInvariant, PatternLimit)]
    private static partial Regex Item();

    [GeneratedRegex(@"^(?:-\s*){3,}$|^(?:\*\s*){3,}$|^(?:_\s*){3,}$", RegexOptions.CultureInvariant, PatternLimit)]
    private static partial Regex Rule();

    [GeneratedRegex(@"^:?-+:?$", RegexOptions.CultureInvariant, PatternLimit)]
    private static partial Regex Separator();

    /// <summary>A bar that is not inside a [[…]], whose words are at most as long as a link's.</summary>
    [GeneratedRegex(@"\|(?![^\[\]\n]{0,300}\]\])", RegexOptions.CultureInvariant, PatternLimit)]
    private static partial Regex CellBars();

    [GeneratedRegex(@"^```\w*$", RegexOptions.CultureInvariant, PatternLimit)]
    private static partial Regex Fence();

    [GeneratedRegex(@"^(?:>\s?)+", RegexOptions.CultureInvariant, PatternLimit)]
    private static partial Regex Quote();

    [GeneratedRegex(@"(?<!\[)\[([^\[\]\n]{1,200})\]\([^()\s]{1,500}\)", RegexOptions.CultureInvariant, PatternLimit)]
    private static partial Regex Address();

    /// <summary>The one pattern that can run long, on asterisks that close nothing: <see cref="Plain"/> goes on without it.</summary>
    [GeneratedRegex(@"(\*\*|__)(?=\S)(.+?)(?<=\S)\1", RegexOptions.CultureInvariant, 100)]
    private static partial Regex Strong();

    [GeneratedRegex(@"(?<![\w*])\*(?=[^\s*])([^*\n]+?)(?<=[^\s*])\*(?![\w*])", RegexOptions.CultureInvariant, PatternLimit)]
    private static partial Regex Emphasis();
}