using System.Globalization;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>What a count mark stands on: a beat (its number), the half between two beats («и»), or a finer part (a dot).</summary>
internal enum CountKind
{
    Beat,
    Half,
    Part,
}

/// <summary>A mark of the count over the notes: where it stands and what it says.</summary>
internal readonly record struct CountMark(Tick At, string Text, CountKind Kind);

/// <summary>A beat a place counts: its bar, its number in the bar from 1, where it starts (a pickup's first may start before the pickup) and how long it is.</summary>
internal readonly record struct CountedBeat(Bar Bar, int Number, long Start, long Ticks);

/// <summary>
/// The count over the notes of a place (brief 4.4.14, 7.18; canvas B-43): the beats by their numbers, stepped by the
/// finest division the place uses. A mark belongs to a position inside the beat, never to a note's look. Words only
/// for beats and halves («1 и 2 и», "1 & 2 &"); sixteenths, triplets and anything finer are the beat's number and a dot
/// for every part of it, with no syllables. The beat is the one the metronome counts
/// (<see cref="ClickPattern.BeatTicks"/>: the dotted quarter in 6/8). A beat cut in three or six keeps its own
/// division; every other beat takes the finest even division of the place, or, in a place cut only in threes (6/8,
/// triplets throughout), the finest of those. Pure.
/// </summary>
internal static class BeatCount
{
    private static readonly int[] s_parts = [1, 2, 3, 4, 6, 8];

    /// <summary>The beats that fall inside <paramref name="span"/>, in order, each bar in the beat its meter counts.</summary>
    public static IEnumerable<CountedBeat> Beats(MeterMap meter, TickSpan span)
    {
        ArgumentNullException.ThrowIfNull(meter);
        for (Bar bar = meter.BarAt(span.Onset); bar.Span.Onset < span.End; bar = meter.GetBar(bar.Number + 1))
        {
            long ticks = ClickPattern.BeatTicks(bar.Signature);
            for (int index = 0; bar.Origin + (index * ticks) < bar.Span.End.Value; index++)
            {
                long start = bar.Origin + (index * ticks);
                if (start + ticks > Math.Max(bar.Span.Onset.Value, span.Onset.Value) && start < span.End.Value)
                {
                    yield return new CountedBeat(bar, index + 1, start, ticks);
                }
            }
        }
    }

    /// <summary>The marks for the notes of a place (<paramref name="chosen"/>) over <paramref name="span"/>, in order.</summary>
    public static IReadOnlyList<CountMark> Of(IEnumerable<Note> chosen, MeterMap meter, TickSpan span, Words words = default)
    {
        ArgumentNullException.ThrowIfNull(chosen);
        long[] onsets = [.. chosen.Select(static note => note.Span.Onset.Value).Distinct().Order()];
        (CountedBeat Beat, int Parts)[] beats = [.. Beats(meter, span).Select(beat => (beat, Parts(beat, onsets)))];
        int even = beats.Select(static beat => beat.Parts).Where(static parts => parts % 3 != 0).DefaultIfEmpty(1).Max();
        int step = even > 1 ? even : beats.Select(static beat => beat.Parts).DefaultIfEmpty(1).Max();
        var marks = new List<CountMark>();
        foreach ((CountedBeat beat, int own) in beats)
        {
            int parts = own % 3 == 0 ? own : step;
            for (int part = 0; part < parts; part++)
            {
                long at = beat.Start + (part * beat.Ticks / parts);
                if (at < Math.Max(beat.Bar.Span.Onset.Value, span.Onset.Value) || at >= Math.Min(beat.Bar.Span.End.Value, span.End.Value))
                {
                    continue;
                }

                marks.Add(part == 0
                    ? new CountMark(new Tick(at), beat.Number.ToString(CultureInfo.InvariantCulture), CountKind.Beat)
                    : parts == 2 ? new CountMark(new Tick(at), words.T("&", "и"), CountKind.Half) : new CountMark(new Tick(at), "·", CountKind.Part));
            }
        }

        return marks;
    }

    /// <summary>The fewest equal parts of the beat that hold every onset in it; 1 where none does (an odd tuplet).</summary>
    private static int Parts(CountedBeat beat, long[] onsets)
    {
        long[] inside = [.. onsets.Where(onset => onset >= beat.Start && onset < beat.Start + beat.Ticks).Select(onset => onset - beat.Start)];
        int index = Array.FindIndex(s_parts, parts => inside.All(offset => offset * parts % beat.Ticks == 0));
        return index < 0 ? 1 : s_parts[index];
    }
}