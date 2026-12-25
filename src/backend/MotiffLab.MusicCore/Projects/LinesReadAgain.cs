using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// The lines of the paper for notes read from it before the app kept them (decision record 0047, "Read again"): the paper is
/// read once more, and each bar of the piece stands on the line its music stands on in the new reading
/// (<see cref="ReadingMatch"/>). Only the lines are taken; the notes read again are let go.
/// </summary>
internal static class LinesReadAgain
{
    /// <summary>
    /// The lines and pages of <paramref name="paper"/>, a new reading with <paramref name="lines"/> of its own, in
    /// <paramref name="piece"/>. Null when the two are not the same music, or bars of the piece have no line of their own there.
    /// </summary>
    public static ScoreLines? In(ImportedPiece piece, ImportedPiece paper, ScoreLines lines)
    {
        Bar[] bars = [.. piece.Meter.BarsBefore(piece.End)], printed = [.. paper.Meter.BarsBefore(paper.End)];
        Dictionary<int, int> index = printed.Select(static (bar, at) => (bar.Number, at)).ToDictionary(static bar => bar.Number, static bar => bar.at);
        var match = new ReadingMatch(piece, paper);
        (Bar Later, bool SameMusic)?[] matched = [.. bars.Select(match.Matched)];
        // Two readings of a page differ in a bar here and there; with a third of the bars other music, it is another edition or piece.
        if (3 * matched.Count(static bar => bar is { SameMusic: true }) < 2 * bars.Length)
        {
            return null;
        }

        int[] lineOf = [.. printed.Select(bar => lines.Lines.Count(start => start <= bar.Span.Onset) - 1)];
        return LinesOf([.. matched.Select(bar => bar is { } found && index.TryGetValue(found.Later.Number, out int at) ? at : (int?)null)], lineOf) is { } own
            ? Starting(bars, own, lines)
            : null;
    }

    /// <summary>
    /// The line of each bar of the piece, given the printed bar it matches (<paramref name="at"/>, null for none) and the line
    /// of each printed bar. Bars with no match between two that have one stand as they are counted: as many printed bars lie
    /// there, or all of it is one line. One bar more than printed (half of a bar torn across two lines, counted as a bar of
    /// its own before) stays with the bar before it. Null when more bars than that have no line.
    /// </summary>
    private static int[]? LinesOf(int?[] at, int[] lineOf)
    {
        int[] own = new int[at.Length];
        for (int bar = 0, before = -1; bar < at.Length; bar++)
        {
            if (at[bar] is { } printed)
            {
                (own[bar], before) = (lineOf[printed], bar);
                continue;
            }

            int next = Array.FindIndex(at, bar, static match => match is not null);
            if (Between(at, lineOf, bar, before, next) is not { } line)
            {
                return null;
            }

            own[bar] = line;
        }

        // Music that goes back to a line before has been matched to a repeat of it.
        return own.Zip(own.Skip(1)).All(static pair => pair.First <= pair.Second) ? own : null;
    }

    /// <summary>The line of a bar with no match of its own, between the matched bars <paramref name="before"/> and <paramref name="next"/> (-1: none on that side).</summary>
    private static int? Between(int?[] at, int[] lineOf, int bar, int before, int next)
    {
        int? counted = before >= 0 ? at[before] + bar - before : at[next] + bar - next;
        bool asPrinted = before < 0 || next < 0 ? counted >= 0 && counted < lineOf.Length : at[next] - at[before] == next - before;
        if (asPrinted)
        {
            return lineOf[counted!.Value];
        }

        int last = next < 0 ? at.Length : next;
        bool oneLine = before >= 0 && next >= 0 && lineOf[at[before]!.Value] == lineOf[at[next]!.Value];
        return before >= 0 && (oneLine || last - before == 2) ? lineOf[at[before]!.Value] : null;
    }

    /// <summary>The lines that begin where the bars go to another line of the paper; a page begins with the first of its lines that is there.</summary>
    private static ScoreLines Starting(Bar[] bars, int[] own, ScoreLines paper)
    {
        int Page(int line) => paper.Pages.Count(start => start <= paper.Lines[line]);
        int[] starts = [.. Enumerable.Range(0, bars.Length).Where(bar => bar == 0 || own[bar] > own[bar - 1])];
        Tick At(int bar) => bar == 0 ? Tick.Zero : bars[bar].Span.Onset;
        return new ScoreLines([.. starts.Select(At)], paper.Pages.Count == 0 ? [] : [.. starts.Where(bar => bar == 0 || Page(own[bar]) > Page(own[bar - 1])).Select(At)]);
    }
}