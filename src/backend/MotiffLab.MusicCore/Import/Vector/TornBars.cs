namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// A bar an engraver tore across two lines: the first line ends with no bar line, and the last bar on it and the first on the
/// next together fill the meter. It is one bar, whole on the line where it began (decision record 0047); one torn across two
/// pages stays in two, as each page is read alone.
/// </summary>
internal static class TornBars
{
    /// <summary>
    /// Puts the next bar into the one at <paramref name="index"/> when the two are one torn bar: every staff lasts alike in each
    /// half, the halves fill the bar of <paramref name="wanted"/> ticks, and no meter, clef or other key is printed between them.
    /// </summary>
    /// <returns>
    /// Where each staff ends in the bar joined, null when they were not: the bar is then timed, and the next is gone from
    /// <paramref name="bars"/>, the one after it begins the line.
    /// </returns>
    public static int[]? Joined(List<VectorBar> bars, int index, double space, int wanted)
    {
        VectorBar bar = bars[index];
        if (GoesOn(bars, index) is not { } rest)
        {
            return null;
        }

        int[] ends = BarTiming.Place(bar, space), more = BarTiming.Place(rest, space);
        if (!BarCheck.Agree(ends, out int first) || !BarCheck.Agree(more, out int second) || first == 0 || second == 0 || first + second != wanted)
        {
            return null;
        }

        foreach (VectorEvent item in rest.Staves.SelectMany(static events => events))
        {
            item.Onset += first;
        }

        bar.Tempos.AddRange(rest.Tempos);
        for (int clef = 0; clef < bar.Clefs.Count; clef++)
        {
            // One that ends the first line stands before the notes of the next.
            bar.Clefs[clef] = bar.Clefs[clef] with { Before = bar.Clefs[clef].Next(bar) ?? bar.Clefs[clef].Next(rest) ?? rest.Staves[bar.Clefs[clef].Staff].MinBy(static item => item.X) };
        }

        for (int staff = 0; staff < bar.Staves.Length; staff++)
        {
            bar.Staves[staff].AddRange(rest.Staves[staff]);
        }

        bar.Doubtful |= rest.Doubtful || rest.HasSmallNotesOfTheirOwn;
        bars.RemoveAt(index + 1);
        if (index + 1 < bars.Count)
        {
            bars[index + 1].StartsLine = true;
        }

        return [.. ends.Zip(more, (end, further) => further > 0 ? first + further : end)];
    }

    /// <summary>The bar that begins the next line, when a bar with no bar line at its end may go on in it: with the same meter, clefs and key.</summary>
    private static VectorBar? GoesOn(List<VectorBar> bars, int index)
    {
        if (!bars[index].IsOpen || index + 1 == bars.Count || bars[index + 1] is not { StartsLine: true, Meter: null, Clefs.Count: 0 } next)
        {
            return null;
        }

        int told = bars.FindLastIndex(index, static each => each.Fifths is not null);
        return next.Fifths is null || told < 0 || bars[told].Fifths == next.Fifths ? next : null;
    }
}