using System.Globalization;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// A label of a приём on a place (brief 4.11.10, decision record 0044): the musician's own word or words on a span of
/// the piece's working notes, with when it was put. A place may carry several, each an entry of its own.
/// </summary>
/// <param name="Span">The place, in the working notes' ticks.</param>
/// <param name="Name">The label as the musician wrote it, one line, never blank.</param>
/// <param name="At">When the label was put on the place, as the app gave it.</param>
/// <param name="Sign">Where the musician led the place's sign, one for all its labels; null where the page puts it.</param>
public sealed record PlaceLabel(TickSpan Span, string Name, DateTimeOffset At, LabelSign? Sign = null)
{
    public string Name { get; } = PlaceLabels.Clean(Name) ?? throw new ArgumentException("A label has a name.", nameof(Name));

    /// <summary>What the label is known by whatever its spelling (<see cref="PlaceLabels.Key"/>).</summary>
    public string Key => PlaceLabels.Key(Name);

    /// <summary>The label on <paramref name="span"/>, where its music went: a sign put by hand goes with it, if it is still over the place.</summary>
    internal PlaceLabel Following(TickSpan span)
    {
        long tick = (Sign?.Tick.Value ?? 0) - Span.Onset.Value + span.Onset.Value;
        bool over = Sign is not null && tick >= span.Onset.Value && tick < span.End.Value;
        return this with { Span = span, Sign = over ? Sign! with { Tick = new Tick(tick) } : null };
    }
}

/// <summary>Where the musician led the sign of a place's labels (brief, «Метка: перенести»): within its place, the labels stay on it.</summary>
/// <param name="Tick">What the sign's left end stands over.</param>
/// <param name="Above">How far the sign's top is over its system's top line, in hundredths of a staff space; below it when negative.</param>
public sealed record LabelSign(Tick Tick, int Above);

/// <summary>
/// The rules of the labels of one piece (decision record 0044), pure: the times are passed in. Two names are one label
/// whatever their letter case, and with ё and е as one letter (<see cref="Same"/>); a place carries a label once; the
/// labels are only the musician's, so nothing here finds a place or proposes a name (brief 4.11.10, rule 16).
/// </summary>
internal static class PlaceLabels
{
    /// <summary>A label's name as it is kept: one line, trimmed (<see cref="PieceMetadata.Clean"/>); null when nothing is left.</summary>
    public static string? Clean(string? name) => PieceMetadata.Clean(name);

    /// <summary>
    /// What a name is matched by, the one rule for a label's identity and for the search (kit, «Метки приёмов»: «ё равно
    /// е, без регистра»): lower case whatever the language, ё as е.
    /// </summary>
    public static string Key(string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        return (Clean(name) ?? string.Empty).ToLower(CultureInfo.InvariantCulture).Replace('ё', 'е');
    }

    /// <summary>Whether two names are one label (<see cref="Key"/>).</summary>
    public static bool Same(string one, string other) => string.Equals(Key(one), Key(other), StringComparison.Ordinal);

    /// <summary>
    /// The labels one to a place and name, by place (onset, then length), then by when they were put, then by name. All those of a
    /// place have the one sign, the first that was led, so it stays whichever of them goes.
    /// </summary>
    public static IReadOnlyList<PlaceLabel> Ordered(IEnumerable<PlaceLabel> labels)
    {
        ArgumentNullException.ThrowIfNull(labels);
        return [.. labels.GroupBy(static label => (label.Span, label.Key)).Select(static same => same.Aggregate(United))
            .OrderBy(static label => label.Span.Onset).ThenBy(static label => label.Span.Duration).ThenBy(static label => label.At).ThenBy(static label => label.Key, StringComparer.Ordinal)
            .GroupBy(static label => label.Span).SelectMany(static place => Signed(place, place.Select(static label => label.Sign).FirstOrDefault(static sign => sign is not null)))];
    }

    /// <summary>The labels of the place <paramref name="span"/>, in the order they were put.</summary>
    public static IReadOnlyList<PlaceLabel> At(IReadOnlyList<PlaceLabel> labels, TickSpan span)
    {
        ArgumentNullException.ThrowIfNull(labels);
        return [.. labels.Where(label => label.Span == span)];
    }

    /// <summary>
    /// <paramref name="labels"/> with <paramref name="name"/> put on <paramref name="span"/> at <paramref name="at"/>. A
    /// label the piece has already under another spelling takes that spelling; one the place carries already changes nothing.
    /// </summary>
    /// <exception cref="ArgumentException">The name is blank.</exception>
    public static IReadOnlyList<PlaceLabel> Added(IReadOnlyList<PlaceLabel> labels, TickSpan span, string name, DateTimeOffset at)
    {
        ArgumentNullException.ThrowIfNull(labels);
        string key = Key(Clean(name) ?? throw new ArgumentException("A label has a name.", nameof(name)));
        if (labels.Any(label => label.Span == span && label.Key == key))
        {
            return labels;
        }

        string spelled = labels.Where(label => label.Key == key).OrderBy(static label => label.At).FirstOrDefault()?.Name ?? name;
        return Ordered(labels.Append(new PlaceLabel(span, spelled, at)));
    }

    /// <summary><paramref name="labels"/> without <paramref name="name"/> on <paramref name="span"/>; the same list when the place does not carry it.</summary>
    public static IReadOnlyList<PlaceLabel> Removed(IReadOnlyList<PlaceLabel> labels, TickSpan span, string name)
    {
        ArgumentNullException.ThrowIfNull(labels);
        string key = Key(name);
        return labels.Any(label => label.Span == span && label.Key == key) ? [.. labels.Where(label => label.Span != span || label.Key != key)] : labels;
    }

    /// <summary>
    /// <paramref name="labels"/> with the label <paramref name="from"/> called <paramref name="to"/> on every place. A
    /// place that carried both carries the one, put when the earlier was; a new spelling of the same name is a rename too.
    /// The same list when the piece has no such label.
    /// </summary>
    /// <exception cref="ArgumentException">The new name is blank.</exception>
    public static IReadOnlyList<PlaceLabel> Renamed(IReadOnlyList<PlaceLabel> labels, string from, string to)
    {
        ArgumentNullException.ThrowIfNull(labels);
        string named = Clean(to) ?? throw new ArgumentException("A label has a name.", nameof(to));
        string key = Key(from);
        if (!labels.Any(label => label.Key == key))
        {
            return labels;
        }

        string into = Key(named);
        return Ordered(labels.Select(label => label.Key == key || label.Key == into ? new PlaceLabel(label.Span, named, label.At, label.Sign) : label));
    }

    /// <summary><paramref name="labels"/> without the label <paramref name="name"/> on any place; the same list when the piece has none.</summary>
    public static IReadOnlyList<PlaceLabel> Deleted(IReadOnlyList<PlaceLabel> labels, string name)
    {
        ArgumentNullException.ThrowIfNull(labels);
        string key = Key(name);
        return labels.Any(label => label.Key == key) ? [.. labels.Where(label => label.Key != key)] : labels;
    }

    /// <summary>
    /// <paramref name="labels"/> with all those of the place <paramref name="from"/> on <paramref name="to"/>, which carries
    /// each once with its own (brief, «Метка: перенести»), or, where the two are one place, with their sign at
    /// <paramref name="sign"/>. When each was put stays. The same list when the place carries none, or stays with no sign told.
    /// </summary>
    public static IReadOnlyList<PlaceLabel> Moved(IReadOnlyList<PlaceLabel> labels, TickSpan from, TickSpan to, LabelSign? sign)
    {
        ArgumentNullException.ThrowIfNull(labels);
        return labels.Any(label => label.Span == from) && (from != to || sign is not null)
            ? Ordered(labels.Select(label => label.Span == from ? label with { Span = to, Sign = from == to ? sign : null } : label))
            : labels;
    }

    /// <summary>
    /// <paramref name="labels"/> with <paramref name="put"/> in place of <paramref name="taken"/>: a step taken back or done
    /// again whatever else was put on the piece since; a label put on such a place since has its sign. Null when one of <paramref name="taken"/> is no longer as it was.
    /// </summary>
    public static IReadOnlyList<PlaceLabel>? Exchanged(IReadOnlyList<PlaceLabel> labels, IReadOnlyList<PlaceLabel> taken, IReadOnlyList<PlaceLabel> put)
    {
        ArgumentNullException.ThrowIfNull(labels);
        if (!taken.All(labels.Contains))
        {
            return null;
        }

        Dictionary<TickSpan, LabelSign?> signs = put.GroupBy(static label => label.Span).ToDictionary(static place => place.Key, static place => place.First().Sign);
        return Ordered(labels.Except(taken).Select(label => signs.TryGetValue(label.Span, out LabelSign? sign) ? label with { Sign = sign } : label).Concat(put));
    }

    /// <summary>
    /// Two copies' labels merged against <paramref name="before"/>, the labels both last agreed on (null: none kept, a
    /// union, 0026 S4), by place and name: one on a single side comes in, unless it was in the base as it is and the other
    /// side took it off; on both, <paramref name="mine"/>'s spelling, the earlier time and the sign the one who led it left
    /// (mine when both did). Never a conflict.
    /// </summary>
    public static IReadOnlyList<PlaceLabel> Merged(IReadOnlyList<PlaceLabel> mine, IReadOnlyList<PlaceLabel> theirs, IReadOnlyList<PlaceLabel>? before)
    {
        ArgumentNullException.ThrowIfNull(mine);
        ArgumentNullException.ThrowIfNull(theirs);
        return Ordered(ThreeWay.Merged(Index(mine), Index(theirs), Index(before ?? []), static (a, b, was) =>
            United(a, b) with { Sign = was is null ? a.Sign ?? b.Sign : a.Sign == was.Sign ? b.Sign : a.Sign }));
    }

    /// <summary>Two records of one label on one place as one: <paramref name="one"/>'s spelling and sign, put when the earlier was.</summary>
    private static PlaceLabel United(PlaceLabel one, PlaceLabel other) =>
        one with { At = other.At < one.At ? other.At : one.At, Sign = one.Sign ?? other.Sign };

    private static IEnumerable<PlaceLabel> Signed(IEnumerable<PlaceLabel> labels, LabelSign? sign) => labels.Select(label => label with { Sign = sign });

    private static Dictionary<(TickSpan, string), PlaceLabel> Index(IReadOnlyList<PlaceLabel> labels) =>
        Ordered(labels).ToDictionary(static label => (label.Span, label.Key));
}