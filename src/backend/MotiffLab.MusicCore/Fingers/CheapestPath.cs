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
    /// <param name="move">What going to the way of group <c>index</c> costs from a way of the group before, with what that way carries.</param>
    /// <param name="carry">What a way carries on, reached from a way that carried the first value.</param>
    public static int[] Through<TWay, TCarry>(
        IReadOnlyList<IReadOnlyList<TWay>> ways,
        Func<TWay, long> cost,
        Func<TWay, TCarry> carried,
        Func<int, TWay, TCarry, TWay, long> move,
        Func<TCarry, TWay, TCarry> carry)
    {
        ArgumentNullException.ThrowIfNull(ways);
        if (ways.Count == 0)
        {
            return [];
        }

        var best = new (long Total, int From, TCarry Carried)[ways.Count][];
        best[0] = [.. ways[0].Select(way => (cost(way), -1, carried(way)))];
        for (int index = 1; index < ways.Count; index++)
        {
            IReadOnlyList<TWay> before = ways[index - 1];
            (long Total, int From, TCarry Carried)[] reached = best[index - 1];
            best[index] = [.. ways[index].Select(way =>
            {
                (long Total, int From, TCarry Carried) cheapest = (long.MaxValue, -1, default!);
                long own = cost(way);
                for (int from = 0; from < before.Count; from++)
                {
                    long total = reached[from].Total + own + move(index, before[from], reached[from].Carried, way);
                    if (total < cheapest.Total)
                    {
                        cheapest = (total, from, carry(reached[from].Carried, way));
                    }
                }

                return cheapest;
            })];
        }

        int[] path = new int[ways.Count];
        int at = 0;
        for (int index = 1; index < best[^1].Length; index++)
        {
            at = best[^1][index].Total < best[^1][at].Total ? index : at;
        }

        for (int index = ways.Count - 1; index >= 0; index--)
        {
            path[index] = at;
            at = best[index][at].From;
        }

        return path;
    }
}
