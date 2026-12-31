namespace MotiffLab.MusicCore.Analysis;

/// <summary>A bar of a stretch of a recording as a machine heard it, in milliseconds of the recording: a guess, all of it.</summary>
/// <param name="Number">Its number from the stretch's first bar; null where no beat was found and it is only a place up to the next bass.</param>
/// <param name="Chord">Null where it is unclear, and where no bass stands under it: the hints name none there either.</param>
/// <param name="Melody">The key its top line rests on longest; null where nothing sounds over the bass.</param>
/// <param name="Bass">Its lowest key in the bass's reach; null without one.</param>
internal sealed record StretchBar(int? Number, long StartMs, long EndMs, ChordLabel? Chord, int? Melody, int? Bass);

/// <summary>
/// What a stretch of a recording sent for its notes comes back as (brief 4.12; canvas B-154): the chord, the melody's main note and the
/// bass of each bar. The chords are told by the hints' rule (<see cref="RecordingHints.ChordOf"/>), so the two never disagree. Pure.
/// </summary>
internal static class StretchBars
{
    /// <summary>The bars of the stretch from <paramref name="startMs"/> to <paramref name="endMs"/>.</summary>
    /// <param name="heard">The notes heard in it, in any order.</param>
    /// <param name="bars">Where each bar starts, in order; null where no beat was found, and the stretch goes from bass to bass.</param>
    public static IReadOnlyList<StretchBar> Of(IEnumerable<HeardKey> heard, IReadOnlyList<long>? bars, long startMs, long endMs)
    {
        HeardKey[] notes = [.. heard.OrderBy(static note => note.StartMs).ThenBy(static note => note.Key)];
        if (notes.Length == 0)
        {
            return [];
        }

        long[] found = [.. bars ?? [.. RecordingHints.Of(notes, startMs, endMs, [], null).Bass.Select(static bass => bass.StartMs)]];
        long[] starts = [startMs, .. found.Where(start => start > startMs && start < endMs)];

        // What sounds before the first bar line is its upbeat: a bar of its own, without a number, unless nothing is struck there.
        bool upbeat = starts.Length > 1 && found[0] > startMs;
        if (upbeat && !notes.Any(note => note.StartMs < starts[1] - RecordingHints.ChordEdgeMs))
        {
            (starts, upbeat) = (starts[1..], false);
        }

        return [.. starts.Select((start, index) =>
        {
            long end = index + 1 < starts.Length ? starts[index + 1] : endMs;
            HeardKey[] struck = [.. notes.Where(note => (index == 0 || note.StartMs >= start - RecordingHints.ChordEdgeMs)
                && note.StartMs < (index + 1 < starts.Length ? end - RecordingHints.ChordEdgeMs : end))];
            int? bass = struck.Where(static note => note.Key <= RecordingHints.HighestBass).Select(static note => (int?)note.Key).Min();
            int? number = bars is null || (upbeat && index == 0) ? null : index + (upbeat ? 0 : 1);
            return new StretchBar(number, start, end, bass is null ? null : RecordingHints.ChordOf(struck), MelodyOf(struck, bass, end), bass);
        })];
    }

    /// <summary>The longest of the notes no higher one sounds over as they are struck, the higher of two as long.</summary>
    private static int? MelodyOf(HeardKey[] struck, int? bass, long endMs) => struck
        .Where(note => note.Key != bass && !struck.Any(other => other.Key > note.Key && other.StartMs <= note.StartMs + RecordingHints.ChordEdgeMs && other.EndMs > note.StartMs))
        .OrderByDescending(note => Math.Min(note.EndMs, endMs) - note.StartMs).ThenByDescending(static note => note.Key)
        .Select(static note => (int?)note.Key).FirstOrDefault();
}
