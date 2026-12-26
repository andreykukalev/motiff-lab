using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Notation;

/// <summary>
/// The note values a span of a bar is written in: each the longest that fits and starts on a multiple of its own length or
/// of the pulse (the dotted quarter in compound meters), and does not cross the middle of a 4/4 or 12/8 bar unless it
/// starts the bar; inside a triplet beat, three values in the time of two. Notes heard in a recording, written for reading,
/// also take a common syncopation as one value (<see cref="Syncopation"/>); rests never do.
/// </summary>
internal static class BarValues
{
    // Note values from longest to shortest: ticks, MEI @dur, dots. The last three are only for
    // bars whose beats are shorter than the grid (x/64, x/128), so every bar can be filled.
    private static readonly (long Ticks, int Dur, int Dots)[] s_values =
    [
        (1920, 1, 0), (1440, 2, 1), (960, 2, 0), (720, 4, 1), (480, 4, 0), (360, 8, 1), (240, 8, 0),
        (180, 16, 1), (120, 16, 0), (60, 32, 0), (30, 64, 0), (15, 128, 0),
    ];

    /// <summary>
    /// The middle of a bar of four beats or pulses (4/4, 12/8): only a value that starts the bar may
    /// cross it, so the second half of the bar stays visible. Zero for other meters.
    /// </summary>
    public static long Middle(TimeSignature signature)
    {
        int pulses = FeltPulse.IsCompound(signature) ? signature.Numerator / 3 : signature.Numerator;
        return pulses >= 4 && pulses % 2 == 0 ? signature.BarTicks / 2 : 0;
    }

    /// <summary>
    /// The values of a span, one after another. A span of a bar off the grid, as one read wrong may be, is written too: from a
    /// place no value may start at, the longest that fits, and the last value takes the crumb left after it (<see cref="IsCrumb"/>).
    /// </summary>
    public static IEnumerable<(long Start, long Ticks, int Dur, int Dots)> Decompose(long from, long to, ValueGrid grid)
    {
        for (long position = from; position < to;)
        {
            long offset = position - grid.Origin;
            (long ticks, int dur, int dots) = s_values.FirstOrDefault(value => value.Ticks <= to - position
                && (offset % Math.Min(value.Ticks, grid.Pulse) == 0 || Syncopation(offset, value.Ticks, value.Dots, grid))
                && (grid.Middle == 0 || offset == 0 || offset >= grid.Middle || offset + value.Ticks <= grid.Middle));
            if (ticks == 0)
            {
                (ticks, dur, dots) = s_values.FirstOrDefault(value => value.Ticks <= to - position, s_values[^1]);
            }

            long next = IsCrumb(to - position - ticks) ? to : position + ticks;
            yield return (position, next - position, dur, dots);
            position = next;
        }
    }

    /// <summary>Whether a time is under a 32nd and no value or sum of values lasts as long: what is left at the end of a bar off the grid.</summary>
    private static bool IsCrumb(long ticks) => ticks < NotationGenerator.Grid && ticks % s_values[^1].Ticks != 0;

    /// <summary>
    /// Whether a value is a common syncopation a reader takes in at a glance, written as one value rather than tied across
    /// the beat (v1.8 з-3а; Elaine Gould, «Behind Bars», 2011, chapter «Meter», on syncopation: the beat and the half-bar
    /// of 4/4 stay visible, except in these patterns). In simple meters, with b the beat: 16th–8th–16th (b/2 from b/4 into
    /// the beat), 16th–dotted 8th (3b/4 from b/4, to the next beat), 8th–quarter–8th (b from b/2, across one beat) and
    /// 8th–dotted quarter (3b/2 from b/2, to a beat). In compound meters only the 8th–quarter inside a dotted-quarter pulse
    /// (2b from b, to the pulse's end); a value across the pulse stays tied. The middle of a 4/4 bar still holds.
    /// </summary>
    private static bool Syncopation(long offset, long ticks, int dots, ValueGrid grid)
    {
        long beat = grid.Beat;
        if (beat == 0)
        {
            return false;
        }

        if (grid.Pulse != beat)
        {
            return dots == 0 && ticks == 2 * beat && offset % grid.Pulse == beat;
        }

        long into = offset % beat;
        return dots == 0
            ? (2 * ticks == beat && into == beat / 4) || (ticks == beat && into == beat / 2)
            : (4 * ticks == 3 * beat && into == beat / 4) || (2 * ticks == 3 * beat && into == beat / 2);
    }

    /// <summary>Rests from one tick to another: never a syncopation.</summary>
    public static IEnumerable<Element> Fill(long from, long to, ValueGrid grid, bool space) =>
        Decompose(from, to, grid with { Beat = 0 }).Select(value => new Rest(value.Start, value.Ticks, value.Dur, value.Dots, space));

    /// <summary>The same with triplet beats; a crumb alone (<see cref="IsCrumb"/>) is left empty.</summary>
    public static IEnumerable<Element> Fill(long from, long to, ValueGrid grid, bool space, TupletSpan[] tuplets) => IsCrumb(to - from) ? []
        : Pieces(from, to, grid with { Beat = 0 }, tuplets).Select(value => new Rest(value.Start, value.Ticks, value.Dur, value.Dots, space) { Tuplet = value.Tuplet });

    /// <summary>
    /// Note values from one tick to another, as <see cref="Decompose"/> writes them, except inside a triplet
    /// beat: there, three values take the time of two, so each is written as its length times 3/2.
    /// </summary>
    public static IEnumerable<(long Start, long Ticks, int Dur, int Dots, TupletSpan? Tuplet)> Pieces(long from, long to, ValueGrid grid, TupletSpan[] tuplets)
    {
        for (long position = from; position < to;)
        {
            if (tuplets.FirstOrDefault(span => span.Start <= position && position < span.End) is { Length: > 0 } span)
            {
                long stop = Math.Min(to, span.End);
                var written = new ValueGrid(0, span.Step * 3 / 2, 0);
                foreach ((long start, long ticks, int dur, int dots) in Decompose((position - span.Start) * 3 / 2, (stop - span.Start) * 3 / 2, written))
                {
                    yield return (span.Start + (start * 2 / 3), ticks * 2 / 3, dur, dots, span);
                }

                position = stop;
            }
            else
            {
                long stop = Math.Min(to, tuplets.Where(next => next.Start > position).Select(next => next.Start).DefaultIfEmpty(to).Min());
                foreach ((long start, long ticks, int dur, int dots) in Decompose(position, stop, grid))
                {
                    yield return (start, ticks, dur, dots, null);
                }

                position = stop;
            }
        }
    }
}