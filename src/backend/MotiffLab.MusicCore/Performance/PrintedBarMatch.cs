using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Performance;

/// <summary>
/// The bars of a piece laid on the bars of a new reading of its paper, whole bars one after the other (decision record 0047,
/// "Notes from before"). Unlike <see cref="ReadingMatch"/>, which follows each onset and takes the first of several places alike,
/// this keeps the bars together: the piece may begin and end anywhere on the paper, a bar read otherwise counts as the bar in
/// its place, and only much music says that printed bars were left out between two bars of the piece. All the best ways to lay
/// them are kept, so what only some of them say is known to be a guess (<see cref="Steps"/>).
/// </summary>
internal sealed class PrintedBarMatch
{
    /// <summary>What a bar with the same music, one much like it, and other music are worth.</summary>
    private const int Same = 4, Alike = 1, Other = -2;

    /// <summary>What it costs to leave printed bars out, or a bar of the piece: more than one bar read otherwise.</summary>
    private const int Left = -9;

    private const int Never = int.MinValue / 2;

    private readonly BarMusic[] _piece;
    private readonly BarMusic[] _paper;

    /// <summary>Each bar of the piece but the last with the one after it, as one bar torn in two.</summary>
    private readonly BarMusic[] _pairs;

    /// <summary>The most the bars up to one of the piece are worth when it ends on a printed bar.</summary>
    private readonly int[,] _best;

    private PrintedBarMatch(BarMusic[] piece, BarMusic[] paper)
    {
        (_piece, _paper) = (piece, paper);
        _pairs = [.. piece.Zip(piece.Skip(1), static (bar, next) => bar.Then(next))];
        _best = new int[piece.Length, paper.Length];
        for (int bar = 0; bar < piece.Length; bar++)
        {
            // The best before each printed bar with some left out, as the row before is read along.
            int single = Never, pair = Never;
            for (int at = 0; at < paper.Length; at++)
            {
                int whole = Worth(bar, 1, at) + Before(bar, at, ref single);
                int before = bar > 0 ? Before(bar - 1, at, ref pair) : Never;
                _best[bar, at] = bar > 0 && Worth(bar - 1, 2, at) is > 0 and int torn ? Math.Max(whole, torn + before) : whole;
            }
        }
    }

    /// <summary>
    /// One step of a best way to lay the bars: <paramref name="Bars"/> bars of the piece from <paramref name="First"/> (two for
    /// one printed bar the piece counts as two) on the printed bar <paramref name="At"/>, after the one the printed bar
    /// <paramref name="Before"/> took, null for the first; with <paramref name="Extra"/>, a bar of the piece between them has none.
    /// </summary>
    public readonly record struct Step(int First, int Bars, int At, int? Before, bool Extra);

    /// <summary>Lays <paramref name="bars"/> of a piece on those <paramref name="printed"/> in a new reading of its paper.</summary>
    public static PrintedBarMatch Of(ImportedPiece piece, IReadOnlyList<Bar> bars, ImportedPiece paper, IReadOnlyList<Bar> printed) =>
        new(BarMusic.Of(piece, bars), BarMusic.Of(paper, printed));

    /// <summary>Whether a step stands on music much like the piece's, not only on a printed bar in its place.</summary>
    public bool IsAlike(Step step) => Worth(step.First, step.Bars, step.At) > 0;

    /// <summary>Whether a step stands on a printed bar that is torn in the piece, but takes only half of it: beside bars left out, the halves may pass for bars read otherwise.</summary>
    public bool IsHalf(Step step) => step.Bars == 1
        && ((step.First > 0 && Worth(step.First - 1, 2, step.At) > 0) || (step.First < _pairs.Length && Worth(step.First, 2, step.At) > 0));

    /// <summary>Every step of every best way to lay the bars, from the last bar back; none when they cannot be laid.</summary>
    public IReadOnlyList<Step> Steps()
    {
        int last = _piece.Length - 1;
        int most = Enumerable.Range(0, _paper.Length).Select(at => _best[last, at]).DefaultIfEmpty(Never).Max();
        var steps = new List<Step>();
        if (most <= Never / 2)
        {
            return steps;
        }

        var ways = new SortedSet<int>[_piece.Length];
        ways[last] = [.. Enumerable.Range(0, _paper.Length).Where(at => _best[last, at] == most)];
        for (int bar = last; bar >= 0; bar--)
        {
            foreach (Step step in (ways[bar] ?? []).SelectMany(at => Into(bar, at)))
            {
                steps.Add(step);
                if (step.Before is { } before)
                {
                    (ways[step.First - (step.Extra ? 2 : 1)] ??= []).Add(before);
                }
            }
        }

        return steps;
    }

    /// <summary>The best before the bar <paramref name="first"/> laid on <paramref name="at"/>; <paramref name="earlier"/> is the best that leaves printed bars out, kept from one printed bar to the next.</summary>
    private int Before(int first, int at, ref int earlier)
    {
        if (first == 0)
        {
            return 0;
        }

        if (at >= 2)
        {
            earlier = Math.Max(earlier, _best[first - 1, at - 2]);
        }

        return at == 0 ? Never
            : Math.Max(_best[first - 1, at - 1], Math.Max(earlier, first >= 2 ? _best[first - 2, at - 1] : Never) + Left);
    }

    /// <summary>The steps that make the best of a bar laid on a printed one.</summary>
    private IEnumerable<Step> Into(int bar, int at)
    {
        for (int bars = 1; bars <= 2 && bars <= bar + 1; bars++)
        {
            int first = bar - bars + 1, worth = Worth(first, bars, at);
            if (bars == 2 && worth <= 0)
            {
                continue;
            }

            int before = _best[bar, at] - worth;
            if (first == 0 && before == 0)
            {
                yield return new Step(first, bars, at, null, false);
            }

            for (int earlier = 0; first > 0 && earlier < at; earlier++)
            {
                if (_best[first - 1, earlier] + (earlier < at - 1 ? Left : 0) == before)
                {
                    yield return new Step(first, bars, at, earlier, false);
                }
            }

            if (first > 1 && at > 0 && _best[first - 2, at - 1] + Left == before)
            {
                yield return new Step(first, bars, at, at - 1, true);
            }
        }
    }

    /// <summary>What <paramref name="bars"/> bars of the piece are worth on a printed bar: two are one torn bar when together they are as long and much alike.</summary>
    private int Worth(int first, int bars, int at)
    {
        if (bars == 1)
        {
            return Worth(_piece[first].Likeness(_paper[at]));
        }

        return _pairs[first].Length == _paper[at].Length ? Worth(_pairs[first].Likeness(_paper[at])) : Other;
    }

    private static int Worth(double likeness) => likeness >= 0.8 ? Same : likeness >= 0.5 ? Alike : Other;
}