using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Notation;

/// <summary>
/// The repeat signs, the endings' brackets and the double and final bar lines of a MusicXML score, by the bars they stand at, for
/// <see cref="NotationGenerator"/> to write as the score prints them. Only signs: the music still plays in the written
/// order (decision record 0006).
/// </summary>
internal sealed class RepeatSigns
{
    private readonly long[] _starts;
    private readonly long[] _ends;
    private readonly long[] _doubles;
    private readonly long[] _finals;
    private readonly IReadOnlyList<MusicXmlEnding> _endings;
    private readonly long _end;

    private RepeatSigns(MusicXmlImport import)
    {
        _starts = At(MusicXmlRepeatDirection.Forward);
        _ends = At(MusicXmlRepeatDirection.Backward);
        _doubles = Lines(static line => line.IsDouble);
        _finals = Lines(static line => line.IsFinal);
        _endings = import.Endings;
        _end = import.Measures.Count == 0 ? 0 : import.Measures[^1].Span.End.Value;

        long[] At(MusicXmlRepeatDirection direction) => [.. import.Repeats.Where(repeat => repeat.Direction == direction).Select(static repeat => repeat.At.Value)];

        long[] Lines(Func<MusicXmlBarline, bool> isOfKind) => [.. import.Barlines.Where(isOfKind).Select(static line => line.At.Value)];
    }

    /// <summary>The signs of a MusicXML import.</summary>
    public static RepeatSigns Of(MusicXmlImport import)
    {
        ArgumentNullException.ThrowIfNull(import);
        return new RepeatSigns(import);
    }

    /// <summary>
    /// The signs of the file a piece is read from; none for one that is not MusicXML, nor once its notes were assembled
    /// (<see cref="ImportedPiece.ScoreXml"/> is null then): its bars are no longer the file's, so a sign could stand at the wrong one.
    /// </summary>
    public static RepeatSigns? Of(ImportedPiece piece) => piece is { MusicXml: { } import, ScoreXml: not null } ? new RepeatSigns(import) : null;

    /// <summary>Whether a repeated part starts at the bar's left bar line.</summary>
    public bool StartsAt(Bar bar) => _starts.Contains(bar.Span.Onset.Value);

    /// <summary>Whether a repeated part ends at the bar's right bar line.</summary>
    public bool EndsAt(Bar bar) => IsAtEnd(_ends, bar);

    /// <summary>The bar's right bar line where the score prints another than a single one; null for a single one, and where a repeat sign stands in its place.</summary>
    public BarLine? LineAfter(Bar bar)
    {
        if (EndsAt(bar) || _starts.Contains(bar.Span.End.Value))
        {
            return null;
        }

        return IsAtEnd(_finals, bar) ? BarLine.Final : IsAtEnd(_doubles, bar) ? BarLine.Double : null;
    }

    /// <summary>Whether one of the positions is the bar's right bar line; the last measure, when short, ends before its bar does.</summary>
    private bool IsAtEnd(long[] positions, Bar bar) =>
        positions.Contains(bar.Span.End.Value) || (positions.Contains(_end) && bar.Span.Onset.Value < _end && _end < bar.Span.End.Value);

    /// <summary>The bracket over the bar, as much of it as stands over the bars written; null under none.</summary>
    public EndingBracket? Over(Bar bar, WrittenBars written) => _endings.FirstOrDefault(ending => ending.Span.Contains(bar.Span.Onset)) is { } ending
        ? new EndingBracket(ending, IsCutBefore: ending.Span.Onset.Value < written.Start, IsCutAfter: ending.Span.End.Value > written.End)
        : null;
}

/// <summary>A bar line other than a single one, with no repeat.</summary>
internal enum BarLine
{
    /// <summary>Two thin lines: the end of a section.</summary>
    Double,

    /// <summary>A thin and a thick line: the end of a piece or a movement.</summary>
    Final,
}

/// <summary>An ending's bracket over the bars written.</summary>
/// <param name="IsCutBefore">It starts before the first bar written: no hook at its left, its number in brackets, as on a new line.</param>
/// <param name="IsCutAfter">It goes on after the last bar written: no hook at its right.</param>
internal sealed record EndingBracket(MusicXmlEnding Ending, bool IsCutBefore, bool IsCutAfter);