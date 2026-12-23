using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>The place the musician set something on: a span in the ticks of the Notes that were working then.</summary>
internal sealed record OwnHome(string Notes, TickSpan Span);

/// <summary>Something the musician said of the music: a chord, a key, a section (<see cref="OwnReading"/>).</summary>
internal interface IOwnWord
{
    /// <summary>Where it was set, once other Notes work; null while those it was set on do (<see cref="FollowedReading"/>).</summary>
    OwnHome? Home { get; }
}

/// <summary>Something the musician said of a stretch of the piece: a chord, a section.</summary>
internal interface IOwnPlace<TSelf> : IOwnWord
{
    TickSpan Span { get; }

    /// <summary>The same thing said of <paramref name="span"/> of the working notes.</summary>
    TSelf On(TickSpan span);

    /// <summary>The same thing, set on <paramref name="home"/>, lying on <paramref name="span"/>.</summary>
    TSelf From(OwnHome? home, TickSpan span);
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
    /// <paramref name="places"/> in time order without an overlap: one that starts inside the one before it starts where
    /// that ends, or goes when it lies within it.
    /// </summary>
    public static IReadOnlyList<T> InOrder<T>(IEnumerable<T> places)
        where T : class, IOwnPlace<T> =>
        [.. Laid(places.OrderBy(static each => each.Span.Onset).ThenByDescending(static each => each.Span.Duration))
            .SelectMany(static left => left).OrderBy(static each => each.Span.Onset)];

    /// <summary>What each of <paramref name="places"/>, in their order, gets of its span once those before it have theirs: the whole, parts of it, or nothing.</summary>
    public static IReadOnlyList<IReadOnlyList<T>> Laid<T>(IEnumerable<T> places)
        where T : class, IOwnPlace<T>
    {
        List<IReadOnlyList<T>> laid = [];
        foreach (T place in places)
        {
            IEnumerable<T> left = [place];
            foreach (T before in laid.SelectMany(static each => each))
            {
                left = [.. left.SelectMany(part => Outside(part, before.Span))];
            }

            laid.Add([.. left]);
        }

        return laid;
    }

    /// <summary>The bars of <paramref name="places"/>, in order.</summary>
    public static int[] Bars(MeterMap meter, params IEnumerable<TickSpan> places) =>
        [.. places.SelectMany(place => Enumerable.Range(meter.BarAt(place.Onset).Number, LastBar(meter, place) - meter.BarAt(place.Onset).Number + 1))];

    /// <summary>The bar <paramref name="place"/> ends in.</summary>
    public static int LastBar(MeterMap meter, TickSpan place) => meter.BarAt(new Tick(place.End.Value - 1)).Number;

    /// <summary>What is left of <paramref name="place"/> once <paramref name="span"/> is another's: the whole of it, one part, two or none.</summary>
    public static IEnumerable<T> Outside<T>(T place, TickSpan span)
        where T : class, IOwnPlace<T> =>
        Outside(place.Span, span).Select(left => left == place.Span ? place : place.On(left));

    /// <summary>What is left of <paramref name="place"/> outside <paramref name="span"/>, in time order.</summary>
    public static IEnumerable<TickSpan> Outside(TickSpan place, TickSpan span)
    {
        if (!place.Overlaps(span))
        {
            yield return place;
            yield break;
        }

        if (place.Onset < span.Onset)
        {
            yield return TickSpan.FromBounds(place.Onset, span.Onset);
        }

        if (place.End > span.End)
        {
            yield return TickSpan.FromBounds(span.End, place.End);
        }
    }
}