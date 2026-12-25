using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects;

/// <summary>A piece of the library as the labels' catalogue reads it: its project's id and the labels its file keeps.</summary>
internal sealed record LabelledPiece(string Project, IReadOnlyList<PlaceLabel> Labels);

/// <summary>A place that carries a label: the piece, the span in its working notes' ticks and when the label was put there.</summary>
internal sealed record LabelledPlace(string Project, TickSpan Span, DateTimeOffset At);

/// <summary>A label of the library: its name as it is shown and its places in every piece, none once it is off them all.</summary>
/// <param name="Name">The spelling of the place the label was put on first; with no place, its word's.</param>
/// <param name="Places">The places, by the library's pieces in their order, then by bars.</param>
/// <param name="Kept">When its word was put on a place last, whether that place still carries it; null for a label with no word kept (<see cref="LabelWords"/>).</param>
internal sealed record CatalogueLabel(string Name, IReadOnlyList<LabelledPlace> Places, DateTimeOffset? Kept)
{
    public string Key => PlaceLabels.Key(Name);

    /// <summary>When the label was put on a place last.</summary>
    public DateTimeOffset LastUsed => Places.Select(static place => (DateTimeOffset?)place.At).Append(Kept).Max() ?? default;
}

/// <summary>How the places of a label are listed (brief 4.11.11: «по пьесам и тактам или по дате отметки»).</summary>
internal enum LabelOrder
{
    /// <summary>By the library's pieces in the order given, then by where the place starts and its length.</summary>
    Pieces,

    /// <summary>By when the label was put on the place, the latest first; places put at one time as by pieces.</summary>
    Date,
}

/// <summary>
/// The labels of приёмы of the whole library (brief 4.11.10, 4.11.11, 6.8.2 item 10; decision record 0044), gathered from
/// the labels each piece's file keeps, as the library gathers its tags, and from the words kept beside the pieces
/// (<see cref="LabelWords"/>), by which a label no place carries any more is still there. A label is
/// one whatever its spelling in each piece (<see cref="PlaceLabels.Key"/>). Only the places are counted: there are no
/// statuses, no other counts and no advice on what to practise (rule 17). Pure: the same pieces in the same order give
/// the same catalogue.
/// </summary>
internal sealed class LabelCatalogue
{
    /// <summary>Where each piece stands in the library's order.</summary>
    private readonly Dictionary<string, int> _order;

    private LabelCatalogue(IReadOnlyList<CatalogueLabel> labels, Dictionary<string, int> order)
    {
        Labels = labels;
        _order = order;
    }

    /// <summary>The labels, the one with most places first (canvas T-03), those with as many by name.</summary>
    public IReadOnlyList<CatalogueLabel> Labels { get; }

    /// <summary>The labels put on a place last, the latest first (brief 4.11.10: «сначала предлагаются последние метки»).</summary>
    public IReadOnlyList<CatalogueLabel> Recent =>
        [.. Labels.OrderByDescending(static label => label.LastUsed).ThenBy(static label => label.Key, StringComparer.Ordinal)];

    /// <summary>The catalogue of <paramref name="pieces"/>, the library's pieces in its order, and the <paramref name="words"/> kept beside them.</summary>
    public static LabelCatalogue Of(IReadOnlyList<LabelledPiece> pieces, LabelWords words)
    {
        ArgumentNullException.ThrowIfNull(pieces);
        ArgumentNullException.ThrowIfNull(words);
        var places = pieces.SelectMany(static piece => PlaceLabels.Ordered(piece.Labels).Select(label => (label.Key, label.Name, Place: new LabelledPlace(piece.Project, label.Span, label.At))));
        Dictionary<string, int> order = new(StringComparer.Ordinal);
        foreach (LabelledPiece piece in pieces)
        {
            order.TryAdd(piece.Project, order.Count);
        }

        Dictionary<string, LabelWord> kept = words.All.ToDictionary(static word => word.Key, StringComparer.Ordinal);
        List<CatalogueLabel> labels = [.. places.GroupBy(static place => place.Key, StringComparer.Ordinal)
            .Select(same => new CatalogueLabel(
                same.OrderBy(static place => place.Place.At).ThenBy(static place => place.Name, StringComparer.Ordinal).First().Name,
                [.. same.Select(static place => place.Place)],
                kept.Remove(same.Key, out LabelWord? word) ? word.At : null))];
        return new LabelCatalogue([.. labels.Concat(kept.Values.Select(static word => new CatalogueLabel(word.Name, [], word.At)))
            .OrderByDescending(static label => label.Places.Count).ThenBy(static label => label.Key, StringComparer.Ordinal)], order);
    }

    /// <summary>The label <paramref name="name"/> names, in any spelling; null when there is no such label.</summary>
    public CatalogueLabel? Find(string name)
    {
        string key = PlaceLabels.Key(name);
        return Labels.FirstOrDefault(label => label.Key == key);
    }

    /// <summary>
    /// The labels that hold what is <paramref name="typed"/>, in any letter case and with ё as е: those that start with it
    /// first, then the others, each by name. With nothing typed, the labels put last (<see cref="Recent"/>).
    /// </summary>
    public IReadOnlyList<CatalogueLabel> Search(string? typed)
    {
        string wanted = PlaceLabels.Key(typed ?? string.Empty);
        return wanted.Length == 0
            ? Recent
            : [.. Labels.Where(label => label.Key.Contains(wanted, StringComparison.Ordinal))
                .OrderBy(label => !label.Key.StartsWith(wanted, StringComparison.Ordinal)).ThenBy(static label => label.Key, StringComparer.Ordinal)];
    }

    /// <summary>
    /// The name «Создать «…»» offers for what is <paramref name="typed"/> (kit, «Метки приёмов»): the text cleaned, or
    /// null when nothing is typed or a label of that name is there already in any spelling.
    /// </summary>
    public string? NewName(string? typed) => PlaceLabels.Clean(typed) is { } name && Find(name) is null ? name : null;

    /// <summary>The places of the label <paramref name="name"/> in <paramref name="order"/>; none when no place carries it.</summary>
    public IReadOnlyList<LabelledPlace> Places(string name, LabelOrder order) => Find(name) is not { } label ? []
        : order == LabelOrder.Date ? [.. label.Places.OrderByDescending(static place => place.At)]
        : label.Places;

    /// <summary>
    /// The place after <paramref name="from"/> among those of the label <paramref name="name"/> in <paramref name="order"/>
    /// (brief 4.11.11, «Следующее место с меткой»); null after the last, as the walk does not go round. From a place that
    /// no longer carries the label (it was taken off on the way), by pieces: the first place after where it stood.
    /// </summary>
    public LabelledPlace? Next(string name, LabelOrder order, string project, TickSpan from)
    {
        IReadOnlyList<LabelledPlace> places = Places(name, order);
        for (int index = 0; index < places.Count; index++)
        {
            if (places[index].Project == project && places[index].Span == from)
            {
                return index + 1 < places.Count ? places[index + 1] : null;
            }
        }

        // Taken off on the way: the first place that stands after it, in its piece or in a later one.
        return order == LabelOrder.Date || !_order.TryGetValue(project, out int piece)
            ? null
            : places.FirstOrDefault(place => (_order[place.Project], place.Span.Onset.Value, place.Span.Duration).CompareTo((piece, from.Onset.Value, from.Duration)) > 0);
    }
}