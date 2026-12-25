using MotiffLab.MusicCore.Import.Vector;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects;

/// <summary>Which lines the musician reads the notes on («Тактов в строке», brief 4.2.7).</summary>
public enum LineChoice
{
    /// <summary>«Обычно»: the lines the app chose, once.</summary>
    Usual,

    /// <summary>«Как в PDF»: the lines of the paper the notes were read from, or of the MusicXML file.</summary>
    Source,

    /// <summary>«Как сейчас»: for notes read before the app kept their lines, those they showed when it began to.</summary>
    Now,

    /// <summary>A number of bars in every line (<see cref="PieceLayout.BarsInLine"/>).</summary>
    Bars,
}

/// <summary>What the lines of <see cref="LineChoice.Source"/> were read from.</summary>
public enum LineSource
{
    /// <summary>A PDF read on the device.</summary>
    Pdf,

    /// <summary>A scan or a photo read by the scan server.</summary>
    Scan,

    /// <summary>The marks of the MusicXML file the musician brought.</summary>
    MusicXml,
}

/// <summary>How wide the bars of a line are; it never moves a bar to another line.</summary>
public enum BarSpacing
{
    /// <summary>«Ровные»: as even as the notes allow without touching.</summary>
    Even,

    /// <summary>«Плотные»: by their notes.</summary>
    Dense,
}

/// <summary>
/// The lines and pages written into the piece for one choice, kept from then on: neither a later version of the app nor
/// another engine of the notes moves them.
/// </summary>
/// <param name="For">The choice they are for.</param>
/// <param name="Lines">Where they begin.</param>
public sealed record KeptLines(LineChoice For, ScoreLines Lines)
{
    /// <summary>What they were read from, for <see cref="LineChoice.Source"/> alone.</summary>
    public LineSource? From { get; init; }

    /// <summary>The size of the notes on that paper, when it told it.</summary>
    public NoteSize? Size { get; init; }
}

/// <summary>
/// How a piece's notes are laid out (project file 27, decision record 0047): which lines the musician chose, the lines and
/// pages written down for each choice, and how wide the bars are. It belongs to the Notes it lays out, by tick.
/// </summary>
public sealed record PieceLayout
{
    /// <summary>The most bars a line can be asked to have.</summary>
    public const int MaxBarsInLine = 16;

    /// <summary>The numbers of bars in a line the app offers.</summary>
    public static IReadOnlyList<int> OfferedBarsInLine { get; } = [2, 3, 4, 5, 6, 8];

    /// <summary>«Обычно», with nothing written down.</summary>
    public static PieceLayout Usual { get; } = new();

    public LineChoice Choice { get; init; }

    /// <summary>With <see cref="LineChoice.Bars"/>, how many bars each line has; null otherwise.</summary>
    public int? BarsInLine { get; init; }

    /// <summary>How wide the bars are; null while the musician has not chosen it for this piece.</summary>
    public BarSpacing? Spacing { get; init; }

    /// <summary>Whether the notes' PDF, scan or photo was read and did not tell its lines («Строки PDF не прочитались»).</summary>
    public bool Unread { get; init; }

    /// <summary>The lines written down, one for a choice at most, in the order of the choices.</summary>
    public IReadOnlyList<KeptLines> Kept { get; init; } = [];

    /// <summary>The lines written down for the choice made; null while there are none.</summary>
    public KeptLines? Shown => KeptFor(Choice);

    /// <summary>Whether «Как сейчас» is a choice: for notes an earlier version of the app read, from then on.</summary>
    public bool HasNow => Choice == LineChoice.Now || KeptFor(LineChoice.Now) is not null;

    /// <summary>The lines written down for a choice; null while there are none.</summary>
    public KeptLines? KeptFor(LineChoice choice) => Kept.FirstOrDefault(kept => kept.For == choice);

    /// <summary>
    /// The layout of notes just read from a PDF, a scan or a photo by <paramref name="engine"/>: on the lines of the paper,
    /// dense, as it is; on the usual ones, marked unread, when the reading does not tell them.
    /// </summary>
    public static PieceLayout OfReading(ImportedPiece piece, string engine)
    {
        ArgumentNullException.ThrowIfNull(engine);
        return SourceOf(piece, ReadFrom(engine)) is { } source
            ? new PieceLayout { Choice = LineChoice.Source, Spacing = BarSpacing.Dense, Kept = [source] }
            : new PieceLayout { Spacing = BarSpacing.Dense, Unread = true };
    }

    /// <summary>What <paramref name="engine"/> read notes from: a PDF on the device, or a scan or a photo on the server.</summary>
    internal static LineSource ReadFrom(string engine) => engine.Contains(VectorReader.Engine, StringComparison.Ordinal) ? LineSource.Pdf : LineSource.Scan;

    /// <summary>
    /// The layout with the lines of the paper the piece was read from, told by <paramref name="paper"/>, a new reading of it on
    /// the device (<see cref="LinesReadAgain"/>), beside the lines written down for the other choices; marked unread, with nothing else changed,
    /// when there is no reading, it does not tell them, or they do not fit the bars. The choice stays the musician's.
    /// </summary>
    public PieceLayout ReadAgain(ImportedPiece piece, ImportedPiece? paper)
    {
        if (paper is null || SourceOf(paper, LineSource.Pdf) is not { } source || LinesReadAgain.In(piece, paper, source.Lines) is not { } lines)
        {
            return this with { Unread = true };
        }

        return this with { Unread = false, Kept = [.. Kept.Append(source with { Lines = lines }).OrderBy(static kept => kept.For)] };
    }

    /// <summary>
    /// The layout of a piece's notes: the one written into it, or, while there is none, notes an earlier version read stand as
    /// they did («Как сейчас»), a MusicXML file with lines of its own on those, any other on the usual ones.
    /// </summary>
    public static PieceLayout Of(Project project, ImportedPiece piece)
    {
        ArgumentNullException.ThrowIfNull(project);
        if (project.Layout is { } layout)
        {
            return layout.Counted(piece);
        }

        KeptLines[] source = project.Scan is { } scan ? [.. OfReading(piece, scan.Engine).Kept] : SourceOf(piece, LineSource.MusicXml) is { } own ? [own] : [];
        return new PieceLayout { Choice = project.Scan is not null ? LineChoice.Now : source.Length > 0 ? LineChoice.Source : LineChoice.Usual, Kept = source };
    }

    /// <summary>The layout with another choice of lines; the lines written down for the others stay, but those of a number of bars in a line, which are counted again.</summary>
    public PieceLayout Choosing(LineChoice choice, int? barsInLine) => this with
    {
        Choice = choice,
        BarsInLine = barsInLine,
        Kept = barsInLine != BarsInLine ? [.. Kept.Where(static kept => kept.For != LineChoice.Bars)] : Kept,
    };

    /// <summary>The layout with the lines of its number of bars in a line counted in <paramref name="piece"/>, when they are not written down.</summary>
    public PieceLayout Counted(ImportedPiece piece) =>
        this is { BarsInLine: { } bars, Shown: null } ? Keeping(ScoreLines.Of(piece.Meter, piece.End, bars)) : this;

    /// <summary>
    /// The layout with <paramref name="lines"/> written down for the choice made. Lines written before stay as they are:
    /// only their pages are taken when they were not told yet and the lines are the same.
    /// </summary>
    public PieceLayout Keeping(ScoreLines lines)
    {
        ArgumentNullException.ThrowIfNull(lines);
        KeptLines kept = Shown is not { } shown ? new KeptLines(Choice, lines)
            : shown.Lines.Lines.SequenceEqual(lines.Lines) ? shown with { Lines = shown.Lines.WithPages(lines.Pages) }
            : shown;
        return this with { Kept = [.. Kept.Where(each => each.For != Choice).Append(kept).OrderBy(static each => each.For)] };
    }

    /// <summary>
    /// The layout of the same notes in two copies of the piece: the other copy's (<paramref name="theirs"/>) when only it changed
    /// since the <paramref name="base"/>, else this one's, never a conflict, with the lines only the other has written down.
    /// </summary>
    internal static PieceLayout? Merged(PieceLayout? mine, PieceLayout? theirs, PieceLayout? @base)
    {
        (PieceLayout? kept, PieceLayout? other) = mine is null || (@base is not null && mine.Equals(@base)) ? (theirs ?? mine, mine) : (mine, theirs);
        KeptLines[] added = [.. (other?.Kept ?? []).Where(lines => lines.For != LineChoice.Bars && kept!.KeptFor(lines.For) is null)];
        return added.Length == 0 ? kept : kept! with { Kept = [.. kept.Kept.Concat(added).OrderBy(static lines => lines.For)] };
    }

    /// <summary>
    /// The layout of a recording's notes when their bars are written again: the same choice, with no lines written down, as those
    /// stood in the bars before.
    /// </summary>
    internal PieceLayout InOtherBars() => this with { Kept = [] };

    /// <summary>The layout of the notes at <paramref name="span"/> alone, a part of the piece; a chosen number of bars in a line is counted again.</summary>
    internal PieceLayout OfPart(TickSpan span) => Moved(lines => lines.Of(span));

    /// <summary>
    /// The layout with a page of <paramref name="length"/> put into the notes at <paramref name="at"/>, which are
    /// <paramref name="after"/> now: the page stands on its own lines, or, when its reading does not tell them, on lines of as
    /// many bars as the others have; a chosen number of bars in a line is counted again.
    /// </summary>
    internal PieceLayout WithPage(ImportedPiece after, Tick at, long length)
    {
        var page = new TickSpan(at, length);
        Tick[]? told = SourceOf(after, LineSource.Scan)?.Lines.Lines.Where(page.Contains).ToArray();
        Tick[] bars = [.. after.Meter.BarsBefore(page.End).Select(static bar => bar.Span.Onset).Where(page.Contains)];
        return Moved(lines =>
        {
            int usual = Math.Max(1, after.Meter.BarsBefore(after.End).Count() - bars.Length) / lines.Lines.Count;
            return lines.WithPage(at, length, told ?? bars.Where((_, index) => index % Math.Max(1, usual) == 0), after.End);
        });
    }

    /// <summary>The layout with its lines moved with the notes; those of a number of bars in a line are left out, to be counted again (<see cref="Of"/>).</summary>
    private PieceLayout Moved(Func<ScoreLines, ScoreLines> to) =>
        this with { Kept = [.. Kept.Where(static kept => kept.For != LineChoice.Bars).Select(kept => kept with { Lines = to(kept.Lines) })] };

    private static KeptLines? SourceOf(ImportedPiece piece, LineSource from)
    {
        if (piece is not { MusicXml: { } import, ScoreXml: { } xml })
        {
            return null;
        }

        var prints = ScorePrints.Of(xml);
        return ScoreLines.OfPrints(prints, [.. import.Measures.Select(static measure => measure.Span.Onset)]) is { } lines ? new KeptLines(LineChoice.Source, lines) { From = from, Size = prints.Size } : null;
    }

    public bool Equals(PieceLayout? other) =>
        other is not null && Choice == other.Choice && BarsInLine == other.BarsInLine && Spacing == other.Spacing && Unread == other.Unread && Kept.SequenceEqual(other.Kept);

    public override int GetHashCode() => HashCode.Combine(Choice, BarsInLine, Spacing, Unread, Kept.Count);
}