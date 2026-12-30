using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Pieces;

/// <summary>A part of one of the musician's phrases (brief 4.3.19): from its start to the next part's, or the phrase's end.</summary>
/// <param name="Index">0 for the phrase's first part, then in order; its letter is <see cref="OwnPhrases.Letter"/>.</param>
/// <param name="Name">The name the musician gave it, or null.</param>
public sealed record OwnPart(int Index, TickSpan Span, string? Name)
{
    /// <summary>Whether <paramref name="letter"/> is the part's, in either alphabet.</summary>
    internal bool IsNamed(string letter) =>
        string.Equals(OwnPhrases.Letter(Index, russian: true), letter, StringComparison.OrdinalIgnoreCase)
        || string.Equals(OwnPhrases.Letter(Index, russian: false), letter, StringComparison.OrdinalIgnoreCase);
}

/// <summary>One of the musician's phrases: from where it starts to the boundary that ends it.</summary>
/// <param name="Number">1 for the first phrase of the piece, then in order: never kept, always counted.</param>
/// <param name="Name">The name the musician gave it, or null.</param>
/// <param name="Parts">Its parts in order, covering it whole; empty for a phrase not divided, else two or more.</param>
public sealed record OwnPhrase(int Number, TickSpan Span, string? Name, IReadOnlyList<OwnPart> Parts)
{
    public bool Equals(OwnPhrase? other) =>
        other is not null && Number == other.Number && Span == other.Span && Name == other.Name && Parts.SequenceEqual(other.Parts);

    public override int GetHashCode() => HashCode.Combine(Number, Span, Name, Parts.Count);
}

/// <summary>A phrase, or one part of it: what «Выбрать фразу», «Назвать» and «Продолжить с фразы N» name.</summary>
/// <param name="Part">The part, or null for the whole phrase.</param>
public sealed record OwnPlace(OwnPhrase Phrase, OwnPart? Part)
{
    /// <summary>The part's span, or the phrase's.</summary>
    public TickSpan Span => Part?.Span ?? Phrase.Span;
}

/// <summary>A name the musician gave to the phrase or the part that starts at <paramref name="At"/>.</summary>
public sealed record PhraseName(Tick At, string Name);

/// <summary>
/// The musician's own phrases and their parts (brief 4.3.4, 4.3.11, 4.3.18, 4.3.19; rule 4 of 7.1; decision record 0043):
/// the only phrases a piece has. The app finds and sets none, seen or hidden.
/// </summary>
/// <remarks>
/// <para>
/// What is kept is what the musician set: the boundaries (<see cref="Ends"/>), the parts' boundaries inside the phrases
/// (<see cref="Cuts"/>), the names by the tick their phrase or part starts at, and the place they stopped at
/// (<see cref="Remembered"/>). The phrases are read from them (<see cref="Phrases"/>): the first starts with the piece,
/// pickup and all, each boundary ends one and starts the next, and after the last boundary the piece is unmarked: that
/// rest is no phrase, has no number and no arrow goes into it (brief 4.3.11, 4.3.18; Andrei's answer 2 of 22.12). The
/// musician closes the last phrase with a boundary at the piece's end, and <see cref="ToEnd"/> says they did. Numbers
/// and letters are counted, never kept.
/// </para>
/// <para>
/// Each list merges value by value between two devices, so a merge can leave a part's boundary or a name where no phrase
/// holds it any more. Those are kept as they came and read as nothing; the next edit here drops them
/// (<c>OwnPhrases.Edits.cs</c>). Pure: the same lists give the same phrases.
/// </para>
/// </remarks>
public sealed partial record OwnPhrases
{
    private IReadOnlyList<OwnPhrase>? _phrases;

    private OwnPhrases(IReadOnlyList<TickSpan> spans, IReadOnlyList<Tick> cuts, IReadOnlyList<PhraseName> names, IReadOnlyList<PhraseName> partNames, Tick? remembered, bool toEnd)
    {
        Spans = spans;
        Ends = [.. spans.Select(static span => span.End)];
        Cuts = cuts;
        Names = names;
        PartNames = partNames;
        Remembered = remembered;
        ToEnd = toEnd && spans.Count > 0;
    }

    /// <summary>Phrases in a row from the piece's start, each ending at one of <paramref name="ends"/>, in time order.</summary>
    private OwnPhrases(IReadOnlyList<Tick> ends, IReadOnlyList<Tick> cuts, IReadOnlyList<PhraseName> names, IReadOnlyList<PhraseName> partNames, Tick? remembered, bool toEnd)
        : this([.. ends.Select((end, index) => TickSpan.FromBounds(index == 0 ? Tick.Zero : ends[index - 1], end))], cuts, names, partNames, remembered, toEnd)
    {
    }

    /// <summary>No phrases: a piece the musician has not marked.</summary>
    public static OwnPhrases None { get; } = new((IReadOnlyList<TickSpan>)[], [], [], [], null, false);

    /// <summary>Where each phrase lies, in time order, none over another.</summary>
    public IReadOnlyList<TickSpan> Spans { get; }

    /// <summary>
    /// Whether music no phrase holds lies before a phrase: only in a file of a later version (project file 28), which this
    /// build shows and never changes. The edits that move boundaries here know phrases in a row alone.
    /// </summary>
    public bool HasGaps => Spans.Where((span, index) => span.Onset != (index == 0 ? Tick.Zero : Spans[index - 1].End)).Any();

    /// <summary>Where each phrase ends, in time order; without gaps (<see cref="HasGaps"/>) the next starts there when one follows.</summary>
    public IReadOnlyList<Tick> Ends { get; }

    /// <summary>The parts' boundaries in time order: each divides the phrase it lies strictly inside.</summary>
    public IReadOnlyList<Tick> Cuts { get; }

    /// <summary>The phrases' names, by the tick the phrase starts at, in time order.</summary>
    public IReadOnlyList<PhraseName> Names { get; }

    /// <summary>The parts' names, by the tick the part starts at, in time order.</summary>
    public IReadOnlyList<PhraseName> PartNames { get; }

    /// <summary>Where the phrase or part the musician stopped at starts («Продолжить с фразы N», brief 4.3.14), or null.</summary>
    public Tick? Remembered { get; }

    /// <summary>
    /// The musician closed the last phrase at the piece's end: the last of <see cref="Ends"/> is that end as it was then,
    /// and the last phrase runs to the piece's end wherever it is now (<see cref="In"/>). False while the piece is
    /// unmarked after the last boundary.
    /// </summary>
    public bool ToEnd { get; }

    public bool IsEmpty => Ends.Count == 0 && Cuts.Count == 0 && Names.Count == 0 && PartNames.Count == 0 && Remembered is null;

    /// <summary>
    /// The phrases from what a file or another copy holds: boundaries after the piece's start, each once, in time order; a
    /// name cleaned (<see cref="PieceMetadata.Clean"/>), the last of two at one tick, none for a blank one.
    /// </summary>
    public static OwnPhrases Of(IEnumerable<Tick> ends, IEnumerable<Tick> cuts, IEnumerable<PhraseName> names, IEnumerable<PhraseName> partNames, Tick? remembered, bool toEnd = false)
    {
        ArgumentNullException.ThrowIfNull(ends);
        ArgumentNullException.ThrowIfNull(cuts);
        ArgumentNullException.ThrowIfNull(names);
        ArgumentNullException.ThrowIfNull(partNames);
        return new OwnPhrases(Ordered(ends), Ordered(cuts), Cleaned(names), Cleaned(partNames), remembered is { } at && at >= Tick.Zero ? at : null, toEnd);
    }

    /// <summary>These phrases lying at <paramref name="spans"/>, each with a start and an end of its own (project file 28), the last closed at the piece's end with <paramref name="toEnd"/>.</summary>
    /// <exception cref="ArgumentException">Two of them lie over each other.</exception>
    internal OwnPhrases LaidAt(IEnumerable<TickSpan> spans, bool toEnd)
    {
        TickSpan[] ordered = [.. spans.OrderBy(static span => span.Onset)];
        return ordered.Zip(ordered.Skip(1)).Any(static pair => pair.First.End > pair.Second.Onset)
            ? throw new ArgumentException("Phrases never lie over each other.", nameof(spans))
            : new OwnPhrases(ordered, Cuts, Names, PartNames, Remembered, toEnd);
    }

    /// <summary>The phrases in time order, numbered from 1, each with its parts.</summary>
    public IReadOnlyList<OwnPhrase> Phrases => _phrases ??= Read();

    /// <summary>
    /// The phrases as they stand in a piece that ends at <paramref name="end"/>: a last phrase the musician closed at the
    /// piece's end (<see cref="ToEnd"/>) ends there, wherever the end was when they closed it (the notes read again, a
    /// page put in), and a last boundary that lies at the piece's end closes the last phrase. After it
    /// <see cref="ToEnd"/> is true exactly when the last boundary is <paramref name="end"/>.
    /// </summary>
    public OwnPhrases In(Tick end)
    {
        // A piece with no notes has no end to read the phrases against: they stay as they were kept.
        if (Spans.Count == 0 || end <= Tick.Zero)
        {
            return this;
        }

        TickSpan last = Spans[^1];
        if (ToEnd && last.End != end && end > last.Onset)
        {
            return new OwnPhrases([.. Spans.Take(Spans.Count - 1), TickSpan.FromBounds(last.Onset, end)], Cuts, Names, PartNames, Remembered, true).Tidy();
        }

        // Closed is exactly "the last boundary is the piece's end": a mark that cannot hold (the piece ends before the
        // last phrase starts) goes.
        bool closed = last.End == end;
        return closed == ToEnd ? this : new OwnPhrases(Spans, Cuts, Names, PartNames, Remembered, closed);
    }

    /// <summary>The phrases that end within a piece ending at <paramref name="end"/>: what a piece shorter than its marks still shows.</summary>
    public IReadOnlyList<OwnPhrase> Within(Tick end) => [.. Phrases.Where(phrase => phrase.Span.End <= end)];

    /// <summary>The phrase that holds <paramref name="at"/>, or null where nothing is marked.</summary>
    public OwnPhrase? PhraseAt(Tick at) => Phrases.FirstOrDefault(phrase => phrase.Span.Contains(at));

    /// <summary>The part that holds <paramref name="at"/> where its phrase is divided, else the phrase; null where nothing is marked.</summary>
    public OwnPlace? PlaceAt(Tick at) =>
        PhraseAt(at) is { } phrase ? new OwnPlace(phrase, phrase.Parts.FirstOrDefault(part => part.Span.Contains(at))) : null;

    /// <summary>The phrase or the part whose span is exactly <paramref name="span"/> (a phrase first), or null: what a chosen place is when it is one of them.</summary>
    public OwnPlace? Matching(TickSpan span)
    {
        foreach (OwnPhrase phrase in Phrases)
        {
            if (phrase.Span == span)
            {
                return new OwnPlace(phrase, null);
            }

            if (phrase.Parts.FirstOrDefault(part => part.Span == span) is { } part)
            {
                return new OwnPlace(phrase, part);
            }
        }

        return null;
    }

    /// <summary>The name the musician gave to the part that holds <paramref name="span"/> whole, else to the phrase that does; null where they gave none.</summary>
    public string? NameOf(TickSpan span) =>
        PlaceAt(span.Onset) is not { } place ? null
        : place.Part is { Name: { } part } && span.End <= place.Span.End ? part
        : span.End <= place.Phrase.Span.End ? place.Phrase.Name
        : null;

    /// <summary>The phrase or part the musician stopped at, as the phrases are now; null with none remembered, or where nothing is marked any more.</summary>
    public OwnPlace? RememberedPlace => Remembered is { } at ? PlaceAt(at) : null;

    /// <summary>
    /// Where a shelf arrow goes (brief 4.3.12; Andrei's answer 2 of 21.12): the neighbouring phrase, counted from the chosen
    /// <paramref name="place"/>'s start or, with none, from the <paramref name="cursor"/>. Only while the place is a part
    /// the arrows go by parts: after a phrase's last part to the next phrase's first, or to that phrase whole when it is
    /// not divided. Null where there is none on that side, and with no phrases: the unmarked rest of the piece after the
    /// last boundary is no phrase, so no arrow goes into it.
    /// </summary>
    public TickSpan? Neighbour(TickSpan? place, Tick cursor, bool after)
    {
        bool byParts = place is { } chosen && Matching(chosen) is { Part: not null };
        TickSpan[] stops = [.. Phrases.SelectMany(phrase => byParts && phrase.Parts.Count > 0 ? phrase.Parts.Select(static part => part.Span) : [phrase.Span])];
        Tick from = place?.Onset ?? cursor;
        return after
            ? stops.Cast<TickSpan?>().FirstOrDefault(stop => stop!.Value.Onset > from)
            : stops.Cast<TickSpan?>().LastOrDefault(stop => stop!.Value.Onset < from);
    }

    /// <summary>The letter of a part by its index: а, б, в… («3а», «3б»; brief 4.3.19) or a, b, c…; its number past the alphabet.</summary>
    public static string Letter(int index, bool russian)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(index);
        string letters = russian ? "абвгдежзиклмнопрстуфхцчшщэюя" : "abcdefghijklmnopqrstuvwxyz";
        return index < letters.Length ? letters[index].ToString() : (index + 1).ToString(System.Globalization.CultureInfo.InvariantCulture);
    }

    public bool Equals(OwnPhrases? other) =>
        other is not null && Spans.SequenceEqual(other.Spans) && Cuts.SequenceEqual(other.Cuts) && Names.SequenceEqual(other.Names)
        && PartNames.SequenceEqual(other.PartNames) && Remembered == other.Remembered && ToEnd == other.ToEnd;

    public override int GetHashCode() => HashCode.Combine(Spans.Count, Cuts.Count, Names.Count, PartNames.Count, Remembered);

    private IReadOnlyList<OwnPhrase> Read()
    {
        var phrases = new List<OwnPhrase>();
        foreach (TickSpan span in Spans)
        {
            Tick[] onsets = [.. Cuts.Where(cut => cut > span.Onset && cut < span.End)];
            OwnPart[] parts = onsets.Length == 0
                ? []
                : [.. onsets.Prepend(span.Onset).Select((onset, index) =>
                    new OwnPart(index, TickSpan.FromBounds(onset, index < onsets.Length ? onsets[index] : span.End), NameAt(PartNames, onset)))];
            phrases.Add(new OwnPhrase(phrases.Count + 1, span, NameAt(Names, span.Onset), parts));
        }

        return phrases;
    }

    private static string? NameAt(IReadOnlyList<PhraseName> names, Tick at) => names.FirstOrDefault(name => name.At == at)?.Name;

    private static Tick[] Ordered(IEnumerable<Tick> ticks) => [.. ticks.Where(static tick => tick > Tick.Zero).Distinct().Order()];

    private static PhraseName[] Cleaned(IEnumerable<PhraseName> names) =>
        [.. names
            .Select(static name => (name.At, Name: PieceMetadata.Clean(name.Name)))
            .Where(static name => name.Name is not null && name.At >= Tick.Zero)
            .GroupBy(static name => name.At, (at, same) => new PhraseName(at, same.Last().Name!))
            .OrderBy(static name => name.At)];
}