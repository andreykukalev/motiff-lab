using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Pieces;

/// <summary>
/// The musician's edits of their phrases and parts (brief 4.3.11, 4.3.14, 4.3.18, 4.3.19): a boundary set, moved or taken
/// away, a phrase divided («Разделить здесь»), a name, the place stopped at. Each gives the phrases after it and leaves
/// behind nothing no phrase holds: a part's boundary outside every phrase and a name where nothing starts go.
/// </summary>
/// <remarks>Pure: the same phrases and the same edit give the same phrases. An edit that cannot be made throws <see cref="ArgumentOutOfRangeException"/>.</remarks>
public sealed partial record OwnPhrases
{
    /// <summary>Where a boundary asked at <paramref name="at"/> stands: at the first of <paramref name="notes"/> to start from there on; at the piece's end when none does.</summary>
    internal static Tick NoteFrom(IEnumerable<Note> notes, Tick at, Tick end) =>
        notes.Where(note => note.Span.Onset >= at).Select(static note => note.Span.Onset).DefaultIfEmpty(end).Min();

    /// <summary>
    /// A phrase boundary set at <paramref name="at"/>: inside a phrase it divides it in two (the first keeps the name, each
    /// its parts); after the last phrase it ends a new one that starts where the last ended, or with the piece, and the
    /// piece is unmarked after it until <see cref="In"/> finds it at the piece's end. A part's boundary there becomes the
    /// phrase's. Unchanged where a boundary already is.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="at"/> is the piece's start.</exception>
    public OwnPhrases StartAt(Tick at)
    {
        if (at <= Tick.Zero)
        {
            throw new ArgumentOutOfRangeException(nameof(at), at, "The first phrase starts with the piece: a boundary stands after its start.");
        }

        return InRow().Contains(at) ? this : new OwnPhrases(Ordered(Ends.Append(at)), [.. Cuts.Where(cut => cut != at)], Names, PartNames, Remembered, ToEnd && at < Ends[^1]).Tidy();
    }

    /// <summary>
    /// «Разделить здесь»: a part's boundary set at <paramref name="at"/>, strictly inside a phrase. Unchanged where the
    /// phrase is already divided there.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">No phrase holds <paramref name="at"/> inside it.</exception>
    public OwnPhrases Split(Tick at)
    {
        if (PhraseAt(at) is not { } phrase || phrase.Span.Onset == at)
        {
            throw new ArgumentOutOfRangeException(nameof(at), at, "A part's boundary stands inside one of the phrases.");
        }

        return Cuts.Contains(at) ? this : new OwnPhrases(Spans, Ordered(Cuts.Append(at)), Names, PartNames, Remembered, ToEnd).Tidy();
    }

    /// <summary>
    /// The boundary at <paramref name="at"/> taken away. A phrase's: the phrase after it joins the one it ended (the name
    /// of the first, else of the second; their parts as they are, the two beside the boundary one part), and the last
    /// boundary takes its phrase with it: the piece is unmarked from the boundary before it, also when that last phrase
    /// was closed at the piece's end. A part's: the two parts are one, under the first's name, else the second's.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">No boundary is at <paramref name="at"/>.</exception>
    public OwnPhrases Remove(Tick at)
    {
        if (!Ends.Contains(at) && Cuts.Contains(at) && PhraseAt(at) is { } divided)
        {
            Tick before = divided.Parts.Last(part => part.Span.Onset < at).Span.Onset;
            return new OwnPhrases(Spans, [.. Cuts.Where(cut => cut != at)], Names, Handed(PartNames, at, before), Remembered, ToEnd).Tidy();
        }

        int index = IndexOfEnd(at);
        Tick start = index == 0 ? Tick.Zero : Ends[index - 1];
        bool last = index == Ends.Count - 1;
        // The parts of the phrase that goes with the last boundary go with it; the first part after a boundary between two
        // phrases starts where the first phrase's last part did.
        Tick[] cuts = [.. Cuts.Where(cut => cut != at && !(last && cut > start))];
        Tick partBefore = Cuts.Where(cut => cut > start && cut < at).DefaultIfEmpty(start).Last();
        return new OwnPhrases([.. Ends.Where(end => end != at)], cuts, last ? Without(Names, start) : Handed(Names, at, start), Handed(PartNames, at, partBefore), Remembered, ToEnd && !last).Tidy();
    }

    /// <summary>
    /// The boundary at <paramref name="from"/> moved to <paramref name="to"/>, between the boundaries either side of it (a
    /// part's within its phrase), with the name of what starts there. A phrase's boundary takes with it the parts'
    /// boundaries it passes: those parts are gone (brief 4.3.19). The last boundary moved leaves the piece's end, so the
    /// piece is unmarked after it.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">No boundary is at <paramref name="from"/>, or <paramref name="to"/> is not between its neighbours.</exception>
    public OwnPhrases Move(Tick from, Tick to)
    {
        if (!Ends.Contains(from) && Cuts.Contains(from) && PhraseAt(from) is { } divided)
        {
            Tick[] around = [divided.Span.Onset, .. Cuts.Where(cut => cut > divided.Span.Onset && cut < divided.Span.End), divided.Span.End];
            Between(around, from, to);
            return new OwnPhrases(Spans, Ordered(Cuts.Where(cut => cut != from).Append(to)), Names, Rekeyed(PartNames, from, to), Remembered == from ? to : Remembered, ToEnd).Tidy();
        }

        int index = IndexOfEnd(from);
        Between([Tick.Zero, .. Ends, new Tick(long.MaxValue)], from, to);
        (Tick low, Tick high) = from < to ? (from, to) : (to, from);
        Tick[] ends = [.. Ends.Select((end, each) => each == index ? to : end)];
        return new OwnPhrases(ends, [.. Cuts.Where(cut => cut < low || cut > high)], Rekeyed(Names, from, to), Rekeyed(PartNames, from, to), Remembered == from ? to : Remembered, ToEnd && index < Ends.Count - 1).Tidy();
    }

    /// <summary>
    /// The phrases and parts that begin or end at the one boundary whose place alone differs in <paramref name="after"/>, each
    /// as it was and as it is there; none where more or less than one boundary differs (one set, taken away, a phrase
    /// divided), nor for a part the boundary passed.
    /// </summary>
    public IEnumerable<(TickSpan Was, TickSpan Now)> MovedTo(OwnPhrases after)
    {
        ArgumentNullException.ThrowIfNull(after);
        if ((Ends.SequenceEqual(after.Ends) ? Moved(Cuts, after.Cuts) : Moved(Ends, after.Ends)) is not (Tick from, Tick to))
        {
            return [];
        }

        Tick At(Tick tick) => tick == from ? to : tick;
        return Phrases.SelectMany(static phrase => phrase.Parts.Select(static part => part.Span).Prepend(phrase.Span))
            .Where(was => (was.Onset == from || was.End == from) && At(was.Onset) < At(was.End))
            .Select(was => (was, TickSpan.FromBounds(At(was.Onset), At(was.End))))
            .Where(place => after.Matching(place.Item2) is not null);
    }

    /// <summary>The one boundary at another tick in <paramref name="after"/>, and that tick; null where they differ otherwise, or not at all.</summary>
    private static (Tick From, Tick To)? Moved(IReadOnlyList<Tick> before, IReadOnlyList<Tick> after)
    {
        (Tick, Tick)[] differ = [.. before.Zip(after).Where(static pair => pair.First != pair.Second)];
        return before.Count == after.Count && differ.Length == 1 ? differ[0] : null;
    }

    /// <summary>
    /// «Назвать»: the phrase that starts at <paramref name="at"/>, or with <paramref name="part"/> the part that starts
    /// there, named <paramref name="name"/> (cleaned, <see cref="PieceMetadata.Clean"/>); a blank name takes the name away.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">No phrase, or no part, starts at <paramref name="at"/>.</exception>
    public OwnPhrases Named(Tick at, bool part, string? name)
    {
        bool starts = part
            ? Phrases.Any(phrase => phrase.Parts.Any(each => each.Span.Onset == at))
            : Phrases.Any(phrase => phrase.Span.Onset == at);
        if (!starts)
        {
            throw new ArgumentOutOfRangeException(nameof(at), at, part ? "No part starts there." : "No phrase starts there.");
        }

        PhraseName[] Renamed(IReadOnlyList<PhraseName> names) => Cleaned(Without(names, at).Append(new PhraseName(at, name ?? "")));
        return part ? new OwnPhrases(Spans, Cuts, Names, Renamed(PartNames), Remembered, ToEnd) : new OwnPhrases(Spans, Cuts, Renamed(Names), PartNames, Remembered, ToEnd);
    }

    /// <summary>
    /// The phrase the musician stopped at kept for «Продолжить с фразы N» (brief 4.3.14): the phrase that holds
    /// <paramref name="at"/>, its part where it is divided. Unchanged where nothing is marked.
    /// </summary>
    public OwnPhrases Remember(Tick at) =>
        PlaceAt(at) is { } place && place.Span.Onset != Remembered ? new OwnPhrases(Spans, Cuts, Names, PartNames, place.Span.Onset, ToEnd) : this;

    /// <summary>
    /// The phrases with every place after the piece's start put where <paramref name="placed"/> says (the notes read again,
    /// a page put in): boundaries that land on one tick are one, and a part's boundary that leaves its phrase goes. A last
    /// phrase closed at the piece's end stays closed: <see cref="In"/> puts its end at the piece's end as it is now.
    /// </summary>
    public OwnPhrases Placed(Func<Tick, Tick> placed)
    {
        ArgumentNullException.ThrowIfNull(placed);
        Tick At(Tick tick) => tick == Tick.Zero ? tick : placed(tick);
        PhraseName[] Moved(IReadOnlyList<PhraseName> names) => Cleaned(names.Select(name => name with { At = At(name.At) }));
        return new OwnPhrases(Ordered(InRow().Select(At)), Ordered(Cuts.Select(At)), Moved(Names), Moved(PartNames), Remembered is { } at ? At(at) : null, ToEnd).Tidy();
    }

    /// <summary>The phrases without what no phrase holds: a part's boundary outside every phrase or on a phrase's own, a name where no phrase or part starts.</summary>
    private OwnPhrases Tidy()
    {
        IReadOnlyList<OwnPhrase> phrases = Phrases;
        HashSet<Tick> starts = [.. phrases.Select(static phrase => phrase.Span.Onset)];
        HashSet<Tick> parts = [.. phrases.SelectMany(static phrase => phrase.Parts).Select(static part => part.Span.Onset)];
        Tick[] cuts = [.. Cuts.Where(cut => parts.Contains(cut) && !starts.Contains(cut))];
        PhraseName[] names = [.. Names.Where(name => starts.Contains(name.At))];
        PhraseName[] partNames = [.. PartNames.Where(name => parts.Contains(name.At))];
        return cuts.Length == Cuts.Count && names.Length == Names.Count && partNames.Length == PartNames.Count ? this : new OwnPhrases(Spans, cuts, names, partNames, Remembered, ToEnd);
    }

    /// <summary><see cref="Ends"/>, for an edit that takes each as the next phrase's start: the facade refuses it on a later build's piece before it comes here.</summary>
    private IReadOnlyList<Tick> InRow() => HasGaps ? throw new InvalidOperationException("Phrases with gaps are only shown by this build.") : Ends;

    private int IndexOfEnd(Tick at)
    {
        IReadOnlyList<Tick> ends = InRow();
        for (int index = 0; index < ends.Count; index++)
        {
            if (ends[index] == at)
            {
                return index;
            }
        }

        throw new ArgumentOutOfRangeException(nameof(at), at, "No boundary is there.");
    }

    /// <summary>Throws unless <paramref name="to"/> lies strictly between the neighbours of <paramref name="from"/> among <paramref name="around"/>.</summary>
    private static void Between(Tick[] around, Tick from, Tick to)
    {
        int index = Array.IndexOf(around, from);
        if (to <= around[index - 1] || to >= around[index + 1])
        {
            throw new ArgumentOutOfRangeException(nameof(to), to, "A boundary moves between the boundaries either side of it.");
        }
    }

    private static PhraseName[] Without(IReadOnlyList<PhraseName> names, Tick at) => [.. names.Where(name => name.At != at)];

    /// <summary>The names with the one at <paramref name="from"/> now at <paramref name="to"/>, in place of any there.</summary>
    private static PhraseName[] Rekeyed(IReadOnlyList<PhraseName> names, Tick from, Tick to) =>
        names.Any(name => name.At == from) ? Cleaned(Without(names, to).Select(name => name.At == from ? name with { At = to } : name)) : [.. names];

    /// <summary>The names once what started at <paramref name="at"/> joined what starts at <paramref name="into"/>: that one's name stays, else this one's is its name.</summary>
    private static PhraseName[] Handed(IReadOnlyList<PhraseName> names, Tick at, Tick into) =>
        names.Any(name => name.At == into) ? Without(names, at) : Rekeyed(names, at, into);
}