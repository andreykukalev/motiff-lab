using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The musician's own reading placed in other notes, or in the same with a page put in (decision record 0046): each place
/// and each key's start where its bar's music went. Places never overlap, so where one whose bar has no match comes to lie
/// on the bar of another, the one whose music is there stays whole and the other keeps the room it leaves; one left with
/// none goes and is counted, for the musician to be told. Pure.
/// </summary>
/// <param name="Near">Where those now are whose bar has no match, kept by the music before it.</param>
/// <param name="Gone">How many had no room.</param>
internal sealed record FollowedReading(OwnReading Reading, IReadOnlyList<Tick> Near, int Gone)
{
    /// <summary><paramref name="own"/> with <paramref name="span"/> placing its chords and sections and <paramref name="at"/> its keys, each saying whether the bar has a match.</summary>
    public static FollowedReading Of(OwnReading own, Func<TickSpan, (TickSpan Span, bool Matched)> span, Func<Tick, (Tick At, bool Matched)> at)
    {
        ArgumentNullException.ThrowIfNull(own);
        ArgumentNullException.ThrowIfNull(span);
        ArgumentNullException.ThrowIfNull(at);
        List<Tick> near = [];
        int gone = 0;

        List<T> Placed<T>(IEnumerable<T> places)
            where T : class, IOwnPlace<T>
        {
            List<T> laid = [];
            (T Place, bool Matched)[] placed = [.. places.Select(place => (place, To: span(place.Span))).Select(static each => (each.place.On(each.To.Span), each.To.Matched)).OrderByDescending(static each => each.Matched)];
            foreach (((T _, bool matched), IReadOnlyList<T> left) in placed.Zip(OwnPlaces.Laid(placed.Select(static each => each.Place))))
            {
                laid.AddRange(left);
                if (left.Count == 0)
                {
                    gone++;
                }
                else if (!matched)
                {
                    near.Add(left[0].Span.Onset);
                }
            }

            return laid;
        }

        List<OwnKey> Keys()
        {
            // A key named for the whole piece stays the whole piece's, unless another key's music now starts the piece.
            (Tick At, bool Matched)[] to = [.. own.Keys.Select(key => key.From == Tick.Zero ? (key.From, true) : at(key.From))];
            Dictionary<Tick, OwnKey> keys = [];
            foreach (((Tick from, bool matched), OwnKey key) in to.Zip(own.Keys).OrderByDescending(static each => each.First.Matched).ThenBy(static each => each.Second.From == Tick.Zero))
            {
                if (!keys.TryAdd(from, key with { From = from }))
                {
                    gone++;
                }
                else if (!matched)
                {
                    near.Add(from);
                }
            }

            return [.. keys.Values];
        }

        var reading = OwnReading.Of(Placed(own.Chords), Keys(), Placed(own.Sections));
        return new FollowedReading(reading, near, gone);
    }
}