using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The musician's own reading placed in other notes (decision record 0046): each chord and section over those of its bars
/// that are there, each key from the first bar it held that is. One rule keeps all of it: each knows where it was set
/// (<see cref="OwnHome"/>) and is looked for from there every time other notes work, so it is back exactly there with the
/// notes it was set on; what is not found, or finds no room among the others, waits (<see cref="OwnReading.Waiting"/>).
/// So nothing is lost, and nothing lies over music it was not set on. Pure.
/// </summary>
/// <param name="Near">Where those now are that began or ended in a bar that is not there.</param>
/// <param name="Waits">How many of those shown until now wait.</param>
internal sealed record FollowedReading(OwnReading Reading, IReadOnlyList<Tick> Near, int Waits)
{
    /// <summary><paramref name="own"/>, shown in the Notes <paramref name="was"/>, placed in the Notes <paramref name="now"/>.</summary>
    /// <param name="end">Where the Notes until now end: the last key holds until there.</param>
    /// <param name="heard">Where a span of the Notes named lies in the new ones; null when its music is not there, or those Notes do not open.</param>
    public static FollowedReading Of(OwnReading own, string was, string now, Tick end, Func<string, TickSpan, HeardPlace?> heard)
    {
        ArgumentNullException.ThrowIfNull(own);
        ArgumentNullException.ThrowIfNull(heard);
        var follow = new Following(was, now, heard);
        var reading = OwnReading.Of(follow.Places(own.Chords, own.Waiting), follow.Keys(own.Keys, own.Waiting, end), follow.Places(own.Sections, own.Waiting));
        return new FollowedReading(reading with { Waiting = follow.Waiting }, follow.Near, follow.Waits);
    }

    /// <summary><paramref name="own"/> in its own Notes (<paramref name="notes"/>) with a page put in: every place <paramref name="moved"/>, the key of the piece's start still from there.</summary>
    public static OwnReading Inserted(OwnReading own, string notes, Func<TickSpan, TickSpan> moved)
    {
        ArgumentNullException.ThrowIfNull(own);
        ArgumentNullException.ThrowIfNull(moved);
        IOwnWord Moved(IOwnWord word) => word.Home is { } home && home.Notes == notes ? At(word, home with { Span = moved(home.Span) }) : word;
        return OwnReading.Of(
            own.Chords.Select(chord => chord.From(chord.Home, moved(chord.Span))),
            own.Keys.Select(key => key.From == Tick.Zero ? key : key with { From = moved(new TickSpan(key.From, 1)).Onset }),
            own.Sections.Select(section => section.From(section.Home, moved(section.Span)))) with
        { Waiting = [.. own.Waiting.Select(Moved)] };
    }

    /// <summary>What was set on <paramref name="home"/>, as it was set.</summary>
    private static IOwnWord At(IOwnWord word, OwnHome home) => word switch
    {
        OwnChord chord => chord.From(home, home.Span),
        OwnSection section => section.From(home, home.Span),
        OwnKey key => key with { From = home.Span.Onset, Home = home },
        _ => throw new ArgumentOutOfRangeException(nameof(word), word, "Neither a chord, a key nor a section."),
    };

    /// <summary>The words of a reading looked for one by one, and what of them is to be told.</summary>
    private sealed class Following(string was, string now, Func<string, TickSpan, HeardPlace?> heard)
    {
        public List<Tick> Near { get; } = [];

        public List<IOwnWord> Waiting { get; } = [];

        public int Waits { get; private set; }

        /// <summary>The chords or the sections, each in the room those before it leave.</summary>
        public List<T> Places<T>(IReadOnlyList<T> shown, IReadOnlyList<IOwnWord> waiting)
            where T : class, IOwnPlace<T>
        {
            List<T> laid = [];
            foreach ((T word, OwnHome home, HeardPlace? found, bool wasShown) in Looked(shown.Select(place => At(place, place.Home ?? new OwnHome(was, place.Span))), waiting.OfType<T>()))
            {
                IEnumerable<T> room = found is null ? [] : [word.From(home.Notes == now ? null : home, found.Span)];
                T[] left = [.. laid.Aggregate(room, (parts, other) => parts.SelectMany(part => OwnPlaces.Outside(part, other.Span)))];
                laid.AddRange(left.Select(part => part.From(home.Notes == now ? null : home, part.Span)));
                Tell(word, left.Length > 0 ? left[0].Span.Onset : null, wasShown, found is { Begins: true, Ends: true });
            }

            return laid;
        }

        /// <summary>The keys, each until the next, so only two that would start together have no room; one named from the start stays the start's, unless another key's music now comes before its own.</summary>
        public List<OwnKey> Keys(IReadOnlyList<OwnKey> shown, IReadOnlyList<IOwnWord> waiting, Tick end)
        {
            OwnHome Home(OwnKey key, int index) => key.Home ?? new OwnHome(
                was, TickSpan.FromBounds(key.From, index + 1 < shown.Count ? shown[index + 1].From : new Tick(Math.Max(end.Value, key.From.Value + 1))));
            List<OwnKey> laid = [];
            foreach ((OwnKey word, OwnHome home, HeardPlace? found, bool wasShown) in Looked(shown.Select((key, index) => At(key, Home(key, index))), waiting.OfType<OwnKey>()))
            {
                Tick? from = found is not null && laid.All(other => other.From != found.Span.Onset) ? found.Span.Onset : null;
                if (from is { } start)
                {
                    laid.Add(word with { From = start, Home = home.Notes == now ? null : home });
                }

                Tell(word, from, wasShown, home.Span.Onset == Tick.Zero || found is { Begins: true });
            }

            int first = laid.FindIndex(key => (key.Home?.Span.Onset ?? key.From) == Tick.Zero);
            if (first >= 0 && laid.All(key => key.From >= laid[first].From))
            {
                laid[first] = laid[first] with { From = Tick.Zero };
            }

            return laid;
        }

        /// <summary>Each word as it was set, once, with where its music is now: those set on the new notes first, as they lie there exactly, then those shown until now, then those that waited.</summary>
        private (T Word, OwnHome Home, HeardPlace? Found, bool Shown)[] Looked<T>(IEnumerable<IOwnWord> shown, IEnumerable<T> waiting)
            where T : IOwnWord =>
            [.. shown.Cast<T>().Select(static word => (Word: word, Shown: true)).Concat(waiting.Select(static word => (Word: word, Shown: false)))
                .DistinctBy(static each => each.Word)
                .OrderByDescending(each => each.Word.Home!.Notes == now)
                .Select(each => (each.Word, each.Word.Home!, each.Word.Home!.Notes == now ? new HeardPlace(each.Word.Home.Span, true, true) : heard(each.Word.Home.Notes, each.Word.Home.Span), each.Shown))];

        /// <summary>One that lies nowhere waits as it was set; of those shown until now, that is told, and so is one that lost its first or last bar.</summary>
        private void Tell(IOwnWord word, Tick? at, bool shown, bool whole)
        {
            if (at is null)
            {
                Waiting.Add(word);
                Waits += shown ? 1 : 0;
            }
            else if (shown && !whole)
            {
                Near.Add(at.Value);
            }
        }
    }
}