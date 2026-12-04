namespace MotiffLab.MusicCore.Fingers;

/// <summary>
/// The cheapest path through groups of notes struck together (Viterbi), the one search both fingering engines take
/// (decision records 0038 and 0039): the guitar's hand on the fretboard (<c>Guitar.Fretboard.Lay</c>) and the piano's
/// fingers (<c>PianoFingering</c>). Each group has its ways to play it (the states), each with its own cost; going
/// from a way of one group to a way of the next costs what <c>move</c> says, given what the path carries to that point
/// (the guitar: where the hand last was; the piano: the fingers still holding a key). Each way of a group keeps the
/// cheapest way to reach it, ties to the way before it found first; the path ends at the cheapest last way, ties to the
/// first. Integer costs: the same groups give the same path.
/// </summary>
internal static class CheapestPath
{
    /// <summary>The way chosen in each group, by its index in the group's ways; empty for no groups.</summary>
    /// <param name="ways">Each group's ways, in order; a group with none has no path.</param>
    /// <param name="cost">What a way costs on its own.</param>
    /// <param name="carried">What a first way carries on.</param>
    /// <param name="move">What going to the way of group <c>index</c> costs from a way of the group before, with what that way carries: 0 or more.</param>
    /// <param name="carry">What a way carries on, reached from a way that carried the first value.</param>
    /// <param name="keep">
    /// How many of the cheapest ways to reach each way it keeps, each with what it carries: one where a move depends only on
    /// the way before (the guitar); more where it depends on what was carried from further back (the piano's fingers each
    /// note took last), so a path dearer at first but cheaper later is not lost.
    /// </param>
    public static int[] Through<TWay, TCarry>(
        IReadOnlyList<IReadOnlyList<TWay>> ways,
        Func<TWay, long> cost,
        Func<TWay, TCarry> carried,
        Func<int, TWay, TCarry, TWay, long> move,
        Func<TCarry, TWay, TCarry> carry,
        int keep = 1)
    {
        ArgumentNullException.ThrowIfNull(ways);
        if (ways.Count == 0)
        {
            return [];
        }

        var best = new Arrival<TCarry>[ways.Count][][];
        best[0] = [.. ways[0].Select(way => new[] { new Arrival<TCarry>(cost(way), -1, -1, carried(way)) })];
        for (int index = 1; index < ways.Count; index++)
        {
            IReadOnlyList<TWay> before = ways[index - 1];
            Arrival<TCarry>[][] reached = best[index - 1];
            int group = index;
            best[index] = [.. ways[index].Select(way => Arrive(group, before, reached, way, cost(way), move, carry, keep))];
        }

        int[] path = new int[ways.Count];
        int at = 0;
        for (int index = 1; index < best[^1].Length; index++)
        {
            at = best[^1][index][0].Total < best[^1][at][0].Total ? index : at;
        }

        int kept = 0;
        for (int index = ways.Count - 1; index >= 0; index--)
        {
            path[index] = at;
            Arrival<TCarry> arrival = best[index][at][kept];
            (at, kept) = (arrival.From, arrival.Rank);
        }

        return path;
    }

    /// <summary>
    /// The <paramref name="keep"/> cheapest ways to reach <paramref name="way"/>, cheapest first, ties to the one found first.
    /// A move costs 0 or more, so an arrival already as dear as the last one kept, and those after it (dearer still), cannot
    /// be kept: their moves are not asked for.
    /// </summary>
    private static Arrival<TCarry>[] Arrive<TWay, TCarry>(
        int index,
        IReadOnlyList<TWay> before,
        Arrival<TCarry>[][] reached,
        TWay way,
        long own,
        Func<int, TWay, TCarry, TWay, long> move,
        Func<TCarry, TWay, TCarry> carry,
        int keep)
    {
        Span<(long Total, int From, int Rank)> kept = stackalloc (long Total, int From, int Rank)[keep];
        int count = 0;
        for (int from = 0; from < before.Count; from++)
        {
            for (int rank = 0; rank < reached[from].Length; rank++)
            {
                if (count == keep && reached[from][rank].Total + own >= kept[keep - 1].Total)
                {
                    break;
                }

                long total = reached[from][rank].Total + own + move(index, before[from], reached[from][rank].Carried, way);
                int at = count;
                while (at > 0 && total < kept[at - 1].Total)
                {
                    at--;
                }

                if (at < keep)
                {
                    kept[at..Math.Min(count, keep - 1)].CopyTo(kept[(at + 1)..]);
                    kept[at] = (total, from, rank);
                    count = Math.Min(count + 1, keep);
                }
            }
        }

        var arrivals = new Arrival<TCarry>[count];
        for (int at = 0; at < count; at++)
        {
            (long total, int from, int rank) = kept[at];
            arrivals[at] = new Arrival<TCarry>(total, from, rank, carry(reached[from][rank].Carried, way));
        }

        return arrivals;
    }

    /// <summary>One way to reach a way: the total so far, the way before and which of its arrivals, and what it carries on.</summary>
    private readonly record struct Arrival<TCarry>(long Total, int From, int Rank, TCarry Carried);
}