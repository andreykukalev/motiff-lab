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
    /// half, the halves fill the bar of <paramref name="wanted"/> ticks, and no meter or clef is printed between them.
    /// </summary>
    /// <returns>Whether they were: the bar is then timed, and the next is gone from <paramref name="bars"/>, the one after it begins the line.</returns>
    public static bool Joined(List<VectorBar> bars, int index, double space, int wanted)
    {
        VectorBar bar = bars[index];
        if (!bar.IsOpen || index + 1 == bars.Count || bars[index + 1] is not { StartsLine: true, Meter: null, Clefs.Count: 0 } rest
            || !BarCheck.Agree(BarTiming.Place(bar, space), out int first) || !BarCheck.Agree(BarTiming.Place(rest, space), out int second)
            || first == 0 || second == 0 || first + second != wanted)
        {
            return false;
        }

        foreach (VectorEvent item in rest.Staves.SelectMany(static events => events))
        {
            item.Onset += first;
        }

        for (int staff = 0; staff < bar.Staves.Length; staff++)
        {
            bar.Staves[staff].AddRange(rest.Staves[staff]);
        }

        bars.RemoveAt(index + 1);
        if (index + 1 < bars.Count)
        {
            bars[index + 1].StartsLine = true;
        }

        return true;
    }
}
