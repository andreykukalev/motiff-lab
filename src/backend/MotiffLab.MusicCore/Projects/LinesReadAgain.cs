using MotiffLab.MusicCore.Performance;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// The lines of the paper for notes read from it before the app kept them (decision record 0047, "Notes from before"): the
/// paper is read once more, and each bar of the piece stands on the line its music stands on in the new reading
/// (<see cref="PrintedBarMatch"/>). Only the lines are taken; the notes read again are let go.
/// </summary>
internal static class LinesReadAgain
{
    /// <summary>How many bars of other music the piece may begin or end with: nothing beyond them tells that they are counted right.</summary>
    private const int UnlikeAtEnds = 2;

    /// <summary>What begins with a bar.</summary>
    private enum Begins
    {
        Nothing,
        Line,
        Page,
    }

    /// <summary>
    /// The lines and pages of <paramref name="paper"/>, a new reading with <paramref name="lines"/> of its own, in
    /// <paramref name="piece"/>. Null when they are not the same music, or it is not certain where a line begins.
    /// </summary>
    public static ScoreLines? In(ImportedPiece piece, ImportedPiece paper, ScoreLines lines)
    {
        Bar[] bars = [.. piece.Meter.BarsBefore(piece.End)], printed = [.. paper.Meter.BarsBefore(paper.End)];
        if (bars.Length == 0)
        {
            return null;
        }

        var match = PrintedBarMatch.Of(piece, bars, paper, printed);
        IReadOnlyList<PrintedBarMatch.Step> steps = match.Steps();
        if (steps.Any(match.IsHalf) || !IsSameMusic(match, steps, bars.Length)
            || Beginnings(steps, bars.Length, [.. printed.Select(bar => Passed(lines.Lines, bar))], [.. printed.Select(bar => Passed(lines.Pages, bar))]) is not { } begins)
        {
            return null;
        }

        Tick[] At(Begins least) => [.. bars.Where((_, bar) => begins[bar] >= least).Select(static bar => bar.Span.Onset)];
        return new ScoreLines(At(Begins.Line), lines.Pages.Count == 0 ? [] : At(Begins.Page));
    }

    private static int Passed(IReadOnlyList<Tick> starts, Bar bar) => starts.Count(start => start <= bar.Span.Onset);

    /// <summary>Whether more than two thirds of the bars hold the paper's music, and all but a few at both ends, in every way to lay them.</summary>
    private static bool IsSameMusic(PrintedBarMatch match, IReadOnlyList<PrintedBarMatch.Step> steps, int bars)
    {
        bool[] alike = new bool[bars];
        foreach (PrintedBarMatch.Step step in steps)
        {
            Array.Fill(alike, true, step.First, step.Bars);
        }

        foreach (PrintedBarMatch.Step step in steps.Where(step => !match.IsAlike(step)))
        {
            Array.Fill(alike, false, step.First, step.Bars);
        }

        return 3 * alike.Count(static same => same) > 2 * bars
            && Array.IndexOf(alike, true) <= UnlikeAtEnds && bars - 1 - Array.LastIndexOf(alike, true) <= UnlikeAtEnds;
    }

    /// <summary>What begins with each bar, given the line and page of each printed bar; null when two ways to lay the bars differ in it.</summary>
    private static Begins[]? Beginnings(IReadOnlyList<PrintedBarMatch.Step> steps, int bars, int[] line, int[] page)
    {
        var begins = new Begins?[bars];
        foreach (PrintedBarMatch.Step step in steps)
        {
            Begins here = step.Before is not { } before || page[step.At] > page[before] ? Begins.Page
                : line[step.At] > line[before] ? Begins.Line : Begins.Nothing;
            // A bar the paper has not may end the line before or begin this one.
            bool untold = step.Extra && here != Begins.Nothing;
            if (untold || (begins[step.First] ?? here) != here)
            {
                return null;
            }

            begins[step.First] = here;
            for (int bar = step.First + 1; bar < step.First + step.Bars; bar++)
            {
                // The second half of a torn bar in one way to lay them, a bar of its own in another.
                if ((begins[bar] ?? Begins.Nothing) != Begins.Nothing)
                {
                    return null;
                }

                begins[bar] = Begins.Nothing;
            }
        }

        return [.. begins.Select(static found => found ?? Begins.Nothing)];
    }
}