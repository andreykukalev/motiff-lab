using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The bars of a place that go by one rhythm: their numbers in order, the bar's length in ticks and where its onsets
/// fall from the bar line. Read once for the rhythm facts' repeated bars (<see cref="MotifAnalyzer"/>) and for how a
/// place's rhythm is made (<see cref="PlaceRhythm"/>).
/// </summary>
internal readonly record struct BarRhythm(int[] Bars, long Length, long[] Onsets)
{
    /// <summary>
    /// The bars wholly inside <paramref name="span"/> that hold one of <paramref name="onsets"/>, grouped by their rhythm,
    /// a group of one too, ordered by their first bar.
    /// </summary>
    public static BarRhythm[] In(IReadOnlyCollection<Tick> onsets, MeterMap meter, TickSpan span)
    {
        var bars = new List<(int Number, long Length, long[] Onsets)>();
        for (Bar bar = meter.BarAt(span.Onset); bar.Span.Onset < span.End; bar = meter.GetBar(bar.Number + 1))
        {
            long[] inBar = [.. onsets.Where(onset => onset >= bar.Span.Onset && onset < bar.Span.End).Select(onset => onset.Value - bar.Span.Onset.Value)];
            if (bar.Span.Onset >= span.Onset && bar.Span.End <= span.End && inBar.Length > 0)
            {
                bars.Add((bar.Number, bar.Span.Duration, inBar));
            }
        }

        return [.. bars
            .GroupBy(bar => $"{bar.Length}:{string.Join(",", bar.Onsets)}")
            .OrderBy(group => group.First().Number)
            .Select(group => new BarRhythm([.. group.Select(bar => bar.Number)], group.First().Length, group.First().Onsets))];
    }
}