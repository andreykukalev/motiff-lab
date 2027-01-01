using System.Globalization;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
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

/// <summary>A place's count: its marks in order, and the starts of the bars where the count is no longer that of the bar before.</summary>
/// <param name="Changes">Another meter, another division of the beat, or the first bar after a stretch with no count; never the place's first bar.</param>
internal sealed record PlaceCount(IReadOnlyList<CountMark> Marks, IReadOnlyList<Tick> Changes);

/// <summary>A beat a place counts: its bar, its number in the bar from 1, where it starts (a pickup's first may start before the pickup) and how long it is.</summary>
internal readonly record struct CountedBeat(Bar Bar, int Number, long Start, long Ticks);

/// <summary>
/// The count over the notes of a place (brief 4.4.14, 7.18; canvas B-43): the beats by their numbers, stepped by the
/// finest division their bar uses. A mark belongs to a position inside the beat, never to a note's look. Words only
/// for beats and halves («1 и 2 и», "1 & 2 &"); sixteenths, triplets and anything finer are the beat's number and a dot
/// for every part of it, with no syllables. The beat is the one the metronome counts
/// (<see cref="ClickPattern.BeatTicks"/>: the dotted quarter in 6/8). A beat cut in three or six keeps its own
/// division; every other beat takes the finest even division of its bar, or, in a bar cut only in threes (6/8,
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

    /// <summary>
    /// The count of the notes of a place (<paramref name="chosen"/>) over <paramref name="span"/>, each bar by its own meter and
    /// its own notes; nothing in <paramref name="free"/>, the stretches whose meter is not known (<see cref="ImportedPiece.FreeTime"/>).
    /// </summary>
    public static PlaceCount Of(IEnumerable<Note> chosen, MeterMap meter, TickSpan span, Words words = default, IReadOnlyList<TickSpan>? free = null)
    {
        ArgumentNullException.ThrowIfNull(chosen);
        long[] onsets = [.. chosen.Select(static note => note.Span.Onset.Value).Distinct().Order()];
        var marks = new List<CountMark>();
        var changes = new List<Tick>();
        (TimeSignature Signature, Division Division)? before = null;
        bool afterFree = false;
        foreach (IGrouping<Bar, CountedBeat> bar in Beats(meter, span).GroupBy(static beat => beat.Bar))
        {
            if (free?.Any(stretch => stretch.Onset <= bar.Key.Span.Onset && bar.Key.Span.Onset < stretch.End) == true)
            {
                afterFree = true;
                continue;
            }

            (CountedBeat Beat, int Parts)[] beats = [.. bar.Select(beat => (beat, Parts(beat, onsets)))];
            Division division = Division.Of(beats.Select(static beat => beat.Parts));
            foreach ((CountedBeat beat, int own) in beats)
            {
                marks.AddRange(Marks(beat, own % 3 == 0 ? own : division.Step, span, words));
            }

            if (afterFree || (before is { } last && (last.Signature != bar.Key.Signature || (!division.BeatsAlone && last.Division != division))))
            {
                changes.Add(bar.Key.Span.Onset);
            }
            else if (before is { } kept && division.BeatsAlone)
            {
                // A bar of beats alone says nothing of how they are cut: the division before it still holds.
                division = kept.Division;
            }

            before = (bar.Key.Signature, division);
            afterFree = false;
        }

        return new PlaceCount(marks, changes);
    }

    /// <summary>The marks of one beat cut in <paramref name="parts"/>, those inside its bar and the place.</summary>
    private static IEnumerable<CountMark> Marks(CountedBeat beat, int parts, TickSpan span, Words words)
    {
        long from = Math.Max(beat.Bar.Span.Onset.Value, span.Onset.Value);
        long to = Math.Min(beat.Bar.Span.End.Value, span.End.Value);
        for (int part = 0; part < parts; part++)
        {
            long at = beat.Start + (part * beat.Ticks / parts);
            if (at >= from && at < to)
            {
                yield return part == 0
                    ? new CountMark(new Tick(at), beat.Number.ToString(CultureInfo.InvariantCulture), CountKind.Beat)
                    : parts == 2 ? new CountMark(new Tick(at), words.Say("analysis.beatCount.sign"), CountKind.Half) : new CountMark(new Tick(at), "·", CountKind.Part);
            }
        }
    }

    /// <summary>The fewest equal parts of the beat that hold every one of <paramref name="onsets"/> (in order) in it; 1 where none does (an odd tuplet).</summary>
    private static int Parts(CountedBeat beat, long[] onsets)
    {
        int first = Array.BinarySearch(onsets, beat.Start);
        long[] inside = [.. onsets.Skip(first < 0 ? ~first : first).TakeWhile(onset => onset < beat.Start + beat.Ticks).Select(onset => onset - beat.Start)];
        int index = Array.FindIndex(s_parts, parts => inside.All(offset => offset * parts % beat.Ticks == 0));
        return index < 0 ? 1 : s_parts[index];
    }

    /// <summary>How a bar's beats are cut: the finest even cut and the finest in threes among them, 1 where there is none.</summary>
    private readonly record struct Division(int Even, int Threes)
    {
        /// <summary>The parts of a beat that is not cut in threes itself.</summary>
        public int Step => Even > 1 ? Even : Threes;

        public bool BeatsAlone => Even == 1 && Threes == 1;

        public static Division Of(IEnumerable<int> parts)
        {
            int[] each = [.. parts];
            return new(
                each.Where(static own => own % 3 != 0).DefaultIfEmpty(1).Max(),
                each.Where(static own => own % 3 == 0).DefaultIfEmpty(1).Max());
        }
    }
}