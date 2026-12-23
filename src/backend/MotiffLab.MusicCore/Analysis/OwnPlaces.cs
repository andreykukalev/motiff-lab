using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>Something the musician said of a stretch of the piece: a chord, a section (<see cref="OwnReading"/>).</summary>
internal interface IOwnPlace<TSelf>
{
    TickSpan Span { get; }

    /// <summary>The same thing said of <paramref name="span"/>.</summary>
    TSelf On(TickSpan span);
}

/// <summary>
/// The one rule of the musician's places that never overlap (decision record 0046): in time order, and where a new one
/// is laid over an old one, the old one gives way and keeps what lies outside it. Pure.
/// </summary>
internal static class OwnPlaces
{
    /// <summary><paramref name="places"/> with nothing in <paramref name="span"/>: one across an edge keeps its rest, one that holds the span on both sides is left as two.</summary>
    public static IReadOnlyList<T> Without<T>(IEnumerable<T> places, TickSpan span)
        where T : class, IOwnPlace<T> =>
        [.. places.SelectMany(place => Outside(place, span))];

    /// <summary><paramref name="places"/> with <paramref name="place"/> laid over them, in time order.</summary>
    public static IReadOnlyList<T> With<T>(IEnumerable<T> places, T place)
        where T : class, IOwnPlace<T> =>
        [.. Without(places, place.Span).Append(place).OrderBy(static each => each.Span.Onset)];

    /// <summary>
    /// <paramref name="places"/> in time order without an overlap: one that starts inside the one before it, as two bars
    /// matched to one bar of other notes can leave, starts where that ends, or goes when it lies within it.
    /// </summary>
    public static IReadOnlyList<T> InOrder<T>(IEnumerable<T> places)
        where T : class, IOwnPlace<T>
    {
        List<T> kept = [];
        foreach (T place in places.OrderBy(static each => each.Span.Onset).ThenByDescending(static each => each.Span.Duration))
        {
            Tick from = kept.Count > 0 && kept[^1].Span.End > place.Span.Onset ? kept[^1].Span.End : place.Span.Onset;
            if (from < place.Span.End)
            {
                kept.Add(from == place.Span.Onset ? place : place.On(TickSpan.FromBounds(from, place.Span.End)));
            }
        }

        return kept;
    }

    /// <summary>What is left of <paramref name="place"/> once <paramref name="span"/> is another's: the whole of it, one part, two or none.</summary>
    public static IEnumerable<T> Outside<T>(T place, TickSpan span)
        where T : class, IOwnPlace<T>
    {
        if (!place.Span.Overlaps(span))
        {
            yield return place;
            yield break;
        }

        if (place.Span.Onset < span.Onset)
        {
            yield return place.On(TickSpan.FromBounds(place.Span.Onset, span.Onset));
        }

        if (place.Span.End > span.End)
        {
            yield return place.On(TickSpan.FromBounds(span.End, place.Span.End));
        }
    }
}
