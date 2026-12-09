using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>The stretches the chord finder reads one at a time: beats, and a bar that plays one figure twice whole (v1.19, E-hmap-13).</summary>
internal static partial class HarmonyAnalyzer
{
    /// <summary>
    /// The beats of the span, each cut to it: a dotted quarter in compound meters, else the meter's beat; a whole bar of the
    /// span that plays one figure twice (<see cref="RepeatsOneFigure"/>) is one window, marked.
    /// </summary>
    private static IEnumerable<(long From, long To, bool Figure)> Windows(Note[] notes, MeterMap meter, TickSpan span)
    {
        long at = span.Onset.Value;
        while (at < span.End.Value)
        {
            Bar bar = meter.BarAt(new Tick(at));
            if (at == bar.Span.Onset.Value && bar.Span.End <= span.End && RepeatsOneFigure(notes, bar))
            {
                yield return (at, bar.Span.End.Value, true);
                at = bar.Span.End.Value;
                continue;
            }

            TimeSignature signature = bar.Signature;
            bool compound = signature.Denominator == 8 && signature.Numerator % 3 == 0 && signature.Numerator > 3;
            long unit = signature.BeatTicks * (compound ? 3 : 1);
            long fromBar = at - bar.Span.Onset.Value;
            long end = Math.Min(Math.Min(bar.Span.Onset.Value + (((fromBar / unit) + 1) * unit), bar.Span.End.Value), span.End.Value);
            yield return (at, end, false);
            at = end;
        }
    }

    /// <summary>
    /// Whether the bar's second half repeats its first note for note (the same pitches at the same places for as long) and no
    /// note crosses the middle or the bar line: a chord spelled out as a figure, Bach's BWV 846 bar by bar. Such a bar holds
    /// one chord, and every tone of its figure is a chord tone, not a passing note (<see cref="Rank"/>).
    /// </summary>
    private static bool RepeatsOneFigure(Note[] notes, Bar bar)
    {
        if (bar.Span.Duration % 2 != 0)
        {
            return false;
        }

        long middle = bar.Span.Onset.Value + (bar.Span.Duration / 2);
        Note[] inBar = [.. notes.Where(note => note.Span.Onset < bar.Span.End && note.Span.End > bar.Span.Onset)];
        if (inBar.Any(note => note.Span.Onset < bar.Span.Onset || note.Span.End > bar.Span.End || (note.Span.Onset.Value < middle && note.Span.End.Value > middle)))
        {
            return false;
        }

        (long, long, int)[] first = Placed(inBar.Where(note => note.Span.Onset.Value < middle), bar.Span.Onset.Value);
        (long, long, int)[] second = Placed(inBar.Where(note => note.Span.Onset.Value >= middle), middle);
        return first.Length >= 2 && first.SequenceEqual(second);
    }

    /// <summary>The notes from <paramref name="start"/> as (place, length, pitch), in time order and then by pitch.</summary>
    private static (long, long, int)[] Placed(IEnumerable<Note> notes, long start) =>
        [.. notes.Select(note => (note.Span.Onset.Value - start, note.Span.Duration, note.Pitch.MidiNumber)).Order()];
}