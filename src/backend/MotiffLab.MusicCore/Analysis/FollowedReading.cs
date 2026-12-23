using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The musician's own reading placed in other notes, or in the same with a page put in (decision record 0046): each chord
/// and section over those of its bars that are there, each key from the first bar it held that is. One none of whose bars
/// is there is kept by the music before it, past the notes' end when that is where it comes; places never overlap, so it
/// gets only the room the others leave, and one left with none goes and is counted, for the musician to be told. Pure.
/// </summary>
/// <param name="Near">Where those now are that began or ended in a bar that is not there.</param>
/// <param name="Gone">How many had no room.</param>
internal sealed record FollowedReading(OwnReading Reading, IReadOnlyList<Tick> Near, int Gone)
{
    /// <summary>Longer than any piece: the last key holds to the end, wherever that is.</summary>
    private const long ToTheEnd = 1L << 34;

    /// <summary><paramref name="own"/> placed in the notes.</summary>
    /// <param name="music">Where the bars of a span that are there lie; null when none is.</param>
    /// <param name="span">Where a span lies by its ends, and whether the bars of both are there.</param>
    /// <param name="at">Where a tick lies, and whether its bar is there.</param>
    /// <param name="end">Where the notes end; nothing kept by the music before it runs over that. Null when every bar is there.</param>
    public static FollowedReading Of(
        OwnReading own, Func<TickSpan, TickSpan?> music, Func<TickSpan, (TickSpan Span, bool Matched)> span, Func<Tick, (Tick At, bool Matched)> at, Tick? end = null)
    {
        ArgumentNullException.ThrowIfNull(own);
        ArgumentNullException.ThrowIfNull(music);
        ArgumentNullException.ThrowIfNull(span);
        ArgumentNullException.ThrowIfNull(at);
        var follow = new Following(music, span, at, end);
        var reading = OwnReading.Of(follow.Places(own.Chords), follow.Keys(own.Keys), follow.Places(own.Sections));
        return new FollowedReading(reading, follow.Near, follow.Gone);
    }

    /// <summary>A key and where it holds, laid beside the others as a place is.</summary>
    private sealed record Reign(OwnKey Key, TickSpan Span) : IOwnPlace<Reign>
    {
        public Reign On(TickSpan span) => this with { Span = span };
    }

    /// <summary>The lists of one reading placed one by one, and what of them is to be told.</summary>
    private sealed class Following(
        Func<TickSpan, TickSpan?> music, Func<TickSpan, (TickSpan Span, bool Matched)> span, Func<Tick, (Tick At, bool Matched)> at, Tick? end)
    {
        public List<Tick> Near { get; } = [];

        public int Gone { get; private set; }

        /// <summary>The chords or the sections; one none of whose bars is there keeps its length.</summary>
        public List<T> Places<T>(IReadOnlyList<T> places)
            where T : class, IOwnPlace<T> =>
            Laid(places.Select(place => (Place: place, Heard: music(place.Span), Near: span(place.Span)))
                .Select(static each => (each.Place.On(each.Heard ?? new TickSpan(each.Near.Span.Onset, each.Place.Span.Duration)), each.Heard is not null, each.Near.Matched)));

        /// <summary>The keys, each heard until the next: one named from the start stays the start's, unless another key's music now starts the piece.</summary>
        public List<OwnKey> Keys(IReadOnlyList<OwnKey> keys)
        {
            (Reign, bool, bool) Located(OwnKey key, int index)
            {
                TickSpan? heard = music(index + 1 < keys.Count ? TickSpan.FromBounds(key.From, keys[index + 1].From) : new TickSpan(key.From, ToTheEnd));
                (Tick near, bool matched) = at(key.From);
                return (new Reign(key, heard ?? new TickSpan(near, 1)), heard is not null, matched || key.From == Tick.Zero);
            }

            List<Reign> laid = [.. Laid(keys.Select(Located)).DistinctBy(static reign => reign.Key.From)];
            return [.. laid.Select(reign => reign.Key.From == Tick.Zero && laid.All(other => other == reign || other.Span.Onset > Tick.Zero) ? reign.Key : reign.Key with { From = reign.Span.Onset })];
        }

        /// <summary>
        /// The places as far as they have room, the parts of one after another: first those <c>Heard</c>, whose music is there,
        /// then the rest on what they leave; one not <c>Whole</c> began or ended in a bar that is not there.
        /// </summary>
        private List<T> Laid<T>(IEnumerable<(T Place, bool Heard, bool Whole)> places)
            where T : class, IOwnPlace<T>
        {
            List<T> laid = [];
            (T Place, bool Heard, bool Whole)[] order = [.. places.OrderByDescending(static each => each.Heard)];
            foreach (((T place, bool heard, bool whole), IReadOnlyList<T> room) in order.Zip(OwnPlaces.Laid(order.Select(static each => each.Place))))
            {
                // One on an ending that is not there waits past the notes' end, as a bookmark there does, for the notes that have it.
                IReadOnlyList<T> left = heard || end is not { } last || place.Span.Onset >= last ? room : [.. room.SelectMany(part => OwnPlaces.Outside(part, new TickSpan(last, ToTheEnd)))];
                laid.AddRange(left);
                if (left.Count == 0)
                {
                    Gone++;
                }
                else if (!whole)
                {
                    Near.Add(left[0].Span.Onset);
                }
            }

            return laid;
        }
    }
}