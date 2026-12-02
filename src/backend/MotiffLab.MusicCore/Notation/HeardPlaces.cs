using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Notation;

/// <summary>
/// Where the notes of a recording written by the piece's Notes start (decision record 0037, section 7; v1.8 з-4): an
/// onset within an eighth of a beat of a place of its bar's rhythm in the Notes (<see cref="BeatPlaces"/>) is written
/// there, and a beat where one is written on a triplet of the Notes is that triplet. Bars without a rhythm, and onsets
/// played clearly otherwise, are written as heard (<see cref="HeardRhythm"/>). Only the writing changes, never a time.
/// </summary>
internal sealed class HeardPlaces
{
    private const long Grid = NotationGenerator.Grid;

    private readonly Bar[] _bars;
    private readonly IReadOnlyList<BeatPlaces?> _places;

    private HeardPlaces(Bar[] bars, IReadOnlyList<BeatPlaces?> places)
    {
        _bars = bars;
        _places = places;
    }

    /// <summary>The places of the bars written, each bar's by its index from the first; null when there are none.</summary>
    public static HeardPlaces? Of(Bar[] bars, IReadOnlyList<BeatPlaces?>? places) =>
        places is { Count: > 0 } && places.Any(place => place is not null) ? new HeardPlaces(bars, places) : null;

    /// <summary>
    /// Where an onset is written: the nearest place of its bar's rhythm when it is within an eighth of a beat and can be
    /// written, on the 32nd grid or a triplet within the bar (one of <paramref name="tuplets"/>, when given), and leaves the
    /// chord before it, written at <paramref name="previous"/>, and its own chord, up to where the onset heard next
    /// (<paramref name="next"/>) is written, no shorter than the bar's shortest value (lead's decision, з-4: the Notes'
    /// places never make a value shorter than the bar has); null for a bar without a rhythm or an onset played otherwise.
    /// </summary>
    public long? Place(long tick, TupletSpan[]? tuplets = null, long previous = -1, long next = -1)
    {
        if (Rhythm(tick) is not (Bar bar, BeatPlaces rhythm) || rhythm.Nearest(tick - bar.Span.Onset.Value) is not long offset)
        {
            return null;
        }

        long placed = bar.Span.Onset.Value + offset;
        bool written = placed % Grid == 0
            || (Tuplet(placed) is not null && (tuplets is null || tuplets.Any(span => span.Start <= placed && placed < span.End && (placed - span.Start) % span.Step == 0)));
        // р-1: the chord placed is not left shorter either (Santiago bar 35: a triplet played, its first note on the Notes'
        // 16th and the second on a 32nd, written 8.–32–32 instead of the triplet as played).
        return written && (previous < 0 || placed - previous >= rhythm.Shortest) && (next < 0 || Following(next, tuplets, placed) - placed >= rhythm.Shortest) ? placed : null;
    }

    /// <summary>Where the onset heard after one written at <paramref name="previous"/> is written: at its place, else as heard.</summary>
    private long Following(long next, TupletSpan[]? tuplets, long previous) => Place(next, tuplets, previous) ?? AsHeard(next, tuplets);

    /// <summary>Where an onset not at a place is written, as the writer snaps it (<see cref="HeardRhythm"/>): on its triplet's grid, else the heard grid.</summary>
    private static long AsHeard(long tick, TupletSpan[]? tuplets) => TupletBeats.SnapIn(tick, tuplets ?? [], NotationGenerator.HeardGrid);

    /// <summary>
    /// The staff's triplet beats with the Notes' rhythm: a beat where two onsets or more are written on triplets of the
    /// Notes off the 32nd grid is that triplet (a single onset near one stays as heard); one found from the
    /// playing (<see cref="TupletBeats.Find"/>) stays unless an onset written by the Notes in it is off its grid, or it meets
    /// one of the Notes'.
    /// </summary>
    public TupletSpan[] Tuplets(TupletSpan[] found, IEnumerable<long> onsets)
    {
        // In order, each after the one before as written, so an onset the shortest value keeps as heard does not count.
        var placed = new List<long>();
        long previous = -1;
        long[] ordered = [.. onsets.Distinct().Order()];
        for (int i = 0; i < ordered.Length; i++)
        {
            long tick = ordered[i];
            long? at = Place(tick, previous: previous, next: i + 1 < ordered.Length ? ordered[i + 1] : -1);
            previous = at ?? AsHeard(tick, null);
            if (at is long written)
            {
                placed.Add(written);
            }
        }

        TupletSpan[] printed = [.. placed
            .Select(Tuplet)
            .OfType<TupletSpan>()
            .GroupBy(span => span.Start)
            .Where(beat => beat.Count() >= 2)
            .Select(beat => beat.MaxBy(span => span.Num))];
        return [.. found
            .Where(span => !printed.Any(other => other.Start < span.End && span.Start < other.End)
                && placed.All(tick => tick < span.Start || tick >= span.End || (tick - span.Start) % span.Step == 0))
            .Concat(printed)
            .OrderBy(span => span.Start)];
    }

    /// <summary>The bar a tick is written in and its rhythm in the Notes; null when it has none.</summary>
    private (Bar Bar, BeatPlaces Rhythm)? Rhythm(long tick)
    {
        int index = Array.FindLastIndex(_bars, bar => bar.Span.Onset.Value <= tick);
        return index >= 0 && index < _places.Count && _places[index] is { } rhythm ? (_bars[index], rhythm) : null;
    }

    /// <summary>
    /// The triplet beat a place off the 32nd grid is written in: three or six to the beat, where its beat can hold one
    /// (<see cref="TupletBeats.Beat"/>); null for any other place.
    /// </summary>
    private TupletSpan? Tuplet(long placed)
    {
        if (placed % Grid == 0 || Rhythm(placed) is not (Bar bar, BeatPlaces rhythm))
        {
            return null;
        }

        long within = (placed - bar.Span.Onset.Value + rhythm.Shift) % rhythm.Beat;
        int num = rhythm.Beat % 6 != 0 ? 0 : within % (rhythm.Beat / 3) == 0 ? 3 : within % (rhythm.Beat / 6) == 0 ? 6 : 0;
        return num == 0 ? null : TupletBeats.Beat(bar, placed, num);
    }
}