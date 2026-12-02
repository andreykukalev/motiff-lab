using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Pieces;

/// <summary>
/// The rhythm a bar of the piece's Notes uses (decision record 0037, section 7; v1.8 з-4): where its notes start within a
/// beat, the start of the beat always among them, the same set for every beat of the bar, so a figure the bar repeats is
/// one set. Even 16ths are {0, ¼, ½, ¾} of the beat, triplet eighths {0, ⅓, ⅔}, a dotted pair {0, ¾}. A note of a
/// recording written in the bar starts at the nearest of these places when it is played within an eighth of a beat of
/// one (<see cref="Nearest"/>); played further from all of them it is written as played. Inferred from the Notes; it
/// changes only how a note is written, never its time or its sound.
/// </summary>
public sealed record BeatPlaces
{
    /// <param name="beat">The beat of the bar's signature, in ticks.</param>
    /// <param name="shift">How far into its beat the bar starts, in ticks: a pickup starts part-way through a beat of a full bar.</param>
    /// <param name="offsets">Where notes start within a beat, in ticks from its start.</param>
    /// <param name="shortest">The shortest value the bar writes, in ticks: the least time from one onset to the next or to the bar's end.</param>
    public BeatPlaces(long beat, long shift, IEnumerable<long> offsets, long shortest)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(shortest);
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(beat);
        ArgumentNullException.ThrowIfNull(offsets);
        Beat = beat;
        Shift = ((shift % beat) + beat) % beat;
        Offsets = [.. offsets.Append(0).Select(offset => ((offset % beat) + beat) % beat).Distinct().Order()];
        Shortest = shortest;
    }

    /// <summary>The beat of the bar's signature, in ticks.</summary>
    public long Beat { get; }

    /// <summary>How far into its beat the bar starts, in ticks.</summary>
    public long Shift { get; }

    /// <summary>Where notes start within a beat, in ticks from its start, in order, from 0.</summary>
    public IReadOnlyList<long> Offsets { get; }

    /// <summary>The shortest value the bar writes, in ticks: a note heard is never written shorter by moving it to a place.</summary>
    public long Shortest { get; }

    /// <summary>The places of a bar of the Notes: where each of its notes starts within its beat.</summary>
    /// <param name="bar">The bar of the Notes.</param>
    /// <param name="notes">The Notes' notes; those starting in the bar are read.</param>
    public static BeatPlaces Of(Bar bar, IEnumerable<Note> notes)
    {
        ArgumentNullException.ThrowIfNull(notes);
        long beat = bar.Signature.BeatTicks;
        long[] onsets = [.. notes.Where(note => bar.Span.Contains(note.Span.Onset)).Select(note => note.Span.Onset.Value).Distinct().Order()];
        long shortest = onsets.Append(bar.Span.End.Value).Zip(onsets.Prepend(bar.Span.Onset.Value), (next, onset) => next - onset).Where(gap => gap > 0).DefaultIfEmpty(beat).Min();
        return new BeatPlaces(beat, bar.Span.Onset.Value - bar.Origin, onsets.Select(onset => onset - bar.Origin), shortest);
    }

    /// <summary>
    /// Where a note starting <paramref name="offset"/> ticks into a bar written by these places is written, in ticks from the
    /// bar's start: the nearest place, the next beat's start included, when it is within an eighth of a beat (the earlier
    /// on a tie); null when every place is further, the note played clearly otherwise, or the place is before the bar.
    /// </summary>
    public long? Nearest(long offset)
    {
        long within = (offset + Shift) % Beat;
        long nearest = Offsets.Append(Beat).MinBy(place => Math.Abs(place - within));
        long placed = offset - within + nearest;
        return Math.Abs(nearest - within) * 8 <= Beat && placed >= 0 ? placed : null;
    }

    public bool Equals(BeatPlaces? other) => other is not null && Beat == other.Beat && Shift == other.Shift && Offsets.SequenceEqual(other.Offsets) && Shortest == other.Shortest;

    public override int GetHashCode() => HashCode.Combine(Beat, Shift, Offsets.Count);
}