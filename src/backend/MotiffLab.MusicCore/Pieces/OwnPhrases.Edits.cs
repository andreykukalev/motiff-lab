using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Pieces;

/// <summary>
/// The musician's edits of their phrases and parts (brief 4.3.11, 4.3.14, 4.3.18, 4.3.19): a place made a phrase, a phrase
/// taken away, a boundary set, moved or taken away, a phrase divided («Разделить здесь»), a name, the place stopped at.
/// Each gives the phrases after it and leaves behind nothing no phrase holds: a part's boundary outside every phrase and
/// a name where nothing starts go. No edit cuts or stretches a phrase it was not asked of.
/// </summary>
/// <remarks>
/// A boundary is where a phrase starts or ends. Two phrases that touch share one, and it moves and goes for both; one with
/// music no phrase holds beside it is that phrase's alone.
/// Pure: the same phrases and the same edit give the same phrases. An edit that cannot be made throws <see cref="ArgumentOutOfRangeException"/>.
/// </remarks>
public sealed partial record OwnPhrases
{
    /// <summary>Where a boundary asked at <paramref name="at"/> stands: at the first of <paramref name="notes"/> to start from there on; at the piece's end when none does.</summary>
    internal static Tick NoteFrom(IEnumerable<Note> notes, Tick at, Tick end) =>
        notes.Where(note => note.Span.Onset >= at).Select(static note => note.Span.Onset).DefaultIfEmpty(end).Min();

    /// <summary>
    /// «Сделать фразой»: <paramref name="place"/> a phrase as it is, named <paramref name="name"/> where it has one. The
    /// phrases after it count one more and keep their names.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="place"/> lies over a phrase: nothing is cut to make room.</exception>
    public OwnPhrases Made(TickSpan place, string? name)
    {
        if (place.Onset < Tick.Zero || Spans.Any(place.Overlaps))
        {
            throw new ArgumentOutOfRangeException(nameof(place), place, "A phrase never lies over another: the place holds music of one.");
        }

        return With([.. Spans, place], Cuts, name is null ? Names : Cleaned(Without(Names, place.Onset).Append(new PhraseName(place.Onset, name))), PartNames, Remembered, ToEnd && place.End <= Spans[^1].Onset);
    }

    /// <summary>
    /// «Убрать фразу»: the phrase that starts at <paramref name="at"/> gone with its parts and names. Those beside it stay as
    /// they are, so music no phrase holds is left in its place; the phrases after it count one less.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">No phrase starts at <paramref name="at"/>.</exception>
    public OwnPhrases Unmade(Tick at)
    {
        TickSpan gone = Spans.Cast<TickSpan?>().FirstOrDefault(span => span!.Value.Onset == at)
            ?? throw new ArgumentOutOfRangeException(nameof(at), at, "No phrase starts there.");
        return With(Spans.Where(span => span != gone), Cuts, Names, PartNames, Remembered, ToEnd && gone != Spans[^1]);
    }

    /// <summary>
    /// A phrase boundary set at <paramref name="at"/>, as a comma by pencil: inside a phrase it divides it in two (the first
    /// keeps the name, each its parts, and a part's boundary there becomes the phrase's); in music no phrase holds it ends a
    /// new phrase that starts where the one before ended, or with the piece. Unchanged where a phrase already ends.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="at"/> is the piece's start.</exception>
    public OwnPhrases StartAt(Tick at)
    {
        if (at <= Tick.Zero)
        {
            throw new ArgumentOutOfRangeException(nameof(at), at, "The first phrase starts with the piece: a boundary stands after its start.");
        }

        if (Ends.Contains(at))
        {
            return this;
        }

        TickSpan? divided = Spans.Cast<TickSpan?>().FirstOrDefault(span => span!.Value.Onset < at && at < span.Value.End);
        Tick from = divided?.Onset ?? Ends.LastOrDefault(end => end < at);
        TickSpan[] set = divided is { } phrase ? [TickSpan.FromBounds(from, at), TickSpan.FromBounds(at, phrase.End)] : [TickSpan.FromBounds(from, at)];
        return With([.. Spans.Where(span => span != divided), .. set], [.. Cuts.Where(cut => cut != at)], Names, PartNames, Remembered, ToEnd && at < Ends[^1]);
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

        return Cuts.Contains(at) ? this : With(Spans, Cuts.Append(at), Names, PartNames, Remembered, ToEnd);
    }

    /// <summary>
    /// The boundary at <paramref name="at"/> taken away. One two phrases share: they are one (the name of the first, else of
    /// the second; their parts as they are, the two beside the boundary one part). One with music no phrase holds beside
    /// it, the piece's end too: its phrase goes (<see cref="Unmade"/>). A part's: the two parts are one, under the first's
    /// name, else the second's.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">No boundary is at <paramref name="at"/>.</exception>
    public OwnPhrases Remove(Tick at)
    {
        if (CutIn(at) is { } divided)
        {
            Tick before = divided.Parts.Last(part => part.Span.Onset < at).Span.Onset;
            return With(Spans, [.. Cuts.Where(cut => cut != at)], Names, Handed(PartNames, at, before), Remembered, ToEnd);
        }

        (TickSpan? ended, TickSpan? begun) = Beside(at);
        if (ended is not { } first || begun is not { } second)
        {
            return Unmade((ended ?? begun)!.Value.Onset);
        }

        // The first part after the boundary starts where the first phrase's last part did.
        Tick partBefore = Cuts.Where(cut => cut > first.Onset && cut < at).DefaultIfEmpty(first.Onset).Last();
        return With([.. Spans.Where(span => span != first && span != second), TickSpan.FromBounds(first.Onset, second.End)], Cuts, Handed(Names, at, first.Onset), Handed(PartNames, at, partBefore), Remembered, ToEnd);
    }

    /// <summary>
    /// The boundary at <paramref name="from"/> moved to <paramref name="to"/>, with the name of what starts there: a part's
    /// within its phrase; one two phrases share for both, within the two; one with music no phrase holds beside it for its
    /// phrase alone, as far as the next phrase that way, which it may touch. A phrase's boundary takes with it the parts'
    /// boundaries it passes: those parts are gone (brief 4.3.19).
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">No boundary is at <paramref name="from"/>, or <paramref name="to"/> is past what it may reach.</exception>
    public OwnPhrases Move(Tick from, Tick to)
    {
        if (CutIn(from) is { } divided)
        {
            Tick[] cuts = [.. Cuts.Where(cut => divided.Span.Contains(cut))];
            Within(cuts.LastOrDefault(cut => cut < from, divided.Span.Onset).Value + 1, to, cuts.FirstOrDefault(cut => cut > from, divided.Span.End).Value - 1);
            return With(Spans, [.. Cuts.Where(cut => cut != from), to], Names, Rekeyed(PartNames, from, to), Remembered == from ? to : Remembered, ToEnd);
        }

        (TickSpan? ended, TickSpan? begun) = Beside(from);
        // A phrase keeps some music; a free boundary may come to touch the next phrase that way.
        long low = ended is { } first ? first.Onset.Value + 1 : Ends.LastOrDefault(end => end < from).Value;
        long high = begun is { } second ? second.End.Value - 1 : Spans.Where(span => span.Onset > from).Select(static span => span.Onset.Value).FirstOrDefault(long.MaxValue);
        Within(low, to, high);
        TickSpan[] spans = [.. Spans.Select(span => span == ended ? TickSpan.FromBounds(span.Onset, to) : span == begun ? TickSpan.FromBounds(to, span.End) : span)];
        (Tick passed, Tick reached) = from < to ? (from, to) : (to, from);
        return With(spans, [.. Cuts.Where(cut => cut < passed || cut > reached)], begun is null ? Names : Rekeyed(Names, from, to), begun is null ? PartNames : Rekeyed(PartNames, from, to),
            Remembered == from && begun is not null ? to : Remembered, ToEnd && spans[^1].End == Ends[^1]);
    }

    /// <summary>
    /// The phrases and parts that begin or end at the one boundary whose place alone differs in <paramref name="after"/>, each
    /// as it was and as it is there; none where more or less than one boundary differs (one set, taken away, a phrase
    /// divided), nor for a part the boundary passed.
    /// </summary>
    public IEnumerable<(TickSpan Was, TickSpan Now)> MovedTo(OwnPhrases after)
    {
        ArgumentNullException.ThrowIfNull(after);
        if (Spans.Count != after.Spans.Count)
        {
            return [];
        }

        if (Spans.SequenceEqual(after.Spans))
        {
            return Cuts.Count == after.Cuts.Count && Cuts.Zip(after.Cuts).Where(static pair => pair.First != pair.Second).ToArray() is [var cut]
                ? Moved(Phrases.SelectMany(static phrase => phrase.Parts), cut.First, cut.Second, after)
                : [];
        }

        // A boundary two phrases shared before or share now is one boundary where both moved it alike; else its phrase's alone.
        ((TickSpan Was, TickSpan Now) Pair, OwnPhrase Phrase)[] differ = [.. Spans.Zip(after.Spans).Zip(Phrases).Where(static each => each.First.First != each.First.Second)];
        (Tick From, Tick To)[] boundaries = [.. differ
            .SelectMany(static each => new[] { (each.Pair.Was.Onset, each.Pair.Now.Onset), (each.Pair.Was.End, each.Pair.Now.End) })
            .Where(static edge => edge.Item1 != edge.Item2).Distinct()];
        return boundaries is not [var moved] ? [] : differ.Select(static each => each.Pair)
            .Concat(differ.SelectMany(each => Moved(each.Phrase.Parts, moved.From, moved.To, after)));
    }

    /// <summary>The <paramref name="parts"/> that begin or end at a boundary moved, as each was and is, those there are yet in <paramref name="after"/>.</summary>
    private static IEnumerable<(TickSpan Was, TickSpan Now)> Moved(IEnumerable<OwnPart> parts, Tick from, Tick to, OwnPhrases after)
    {
        Tick At(Tick tick) => tick == from ? to : tick;
        return parts.Select(static part => part.Span)
            .Where(was => (was.Onset == from || was.End == from) && At(was.Onset) < At(was.End))
            .Select(was => (was, TickSpan.FromBounds(At(was.Onset), At(was.End))))
            .Where(place => after.Matching(place.Item2) is not null);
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
    /// The phrases an edit of <paramref name="before"/> left, each new place among them with no name of its own under the one
    /// <paramref name="nameOf"/> gives that place: the name of a place that became a phrase is the phrase's.
    /// </summary>
    internal OwnPhrases NamedAsPlaces(OwnPhrases before, Func<TickSpan, string?> nameOf) =>
        Spans.Except(before.Spans).Where(span => Names.All(name => name.At != span.Onset))
            .Aggregate(this, (phrases, span) => nameOf(span) is { } name ? phrases.Named(span.Onset, part: false, name) : phrases);

    /// <summary>
    /// The phrase the musician stopped at kept for «Продолжить с фразы N» (brief 4.3.14): the phrase that holds
    /// <paramref name="at"/>, its part where it is divided. Unchanged where nothing is marked.
    /// </summary>
    public OwnPhrases Remember(Tick at) =>
        PlaceAt(at) is { } place && place.Span.Onset != Remembered ? new OwnPhrases(Spans, Cuts, Names, PartNames, place.Span.Onset, ToEnd) : this;

    /// <summary>
    /// The phrases with every place put where <paramref name="starts"/> says of a tick something starts at and
    /// <paramref name="ends"/> of one a phrase ends at (the notes read again, a page put in): a phrase with nothing left
    /// goes, its name to one that starts there with none; one put over the phrase before it starts where that one ends,
    /// under its own name; a part's boundary that leaves its phrase goes. A last phrase closed at the piece's end stays
    /// closed: <see cref="In"/> puts its end at the piece's end as it is now.
    /// </summary>
    public OwnPhrases Placed(Func<Tick, Tick> starts, Func<Tick, Tick> ends)
    {
        ArgumentNullException.ThrowIfNull(starts);
        ArgumentNullException.ThrowIfNull(ends);
        List<TickSpan> spans = [];
        // Where each phrase left starts now, by where it did: what is kept by its start goes there with it.
        Dictionary<Tick, Tick> now = [];
        Tick reached = Tick.Zero;
        foreach (TickSpan span in Spans)
        {
            (Tick onset, Tick end) = (Max(starts(span.Onset), reached), ends(span.End));
            if (onset < end)
            {
                spans.Add(TickSpan.FromBounds(onset, end));
                now[span.Onset] = onset;
                reached = end;
            }
        }

        Tick At(Tick tick) => now.TryGetValue(tick, out Tick placed) ? placed : starts(tick);
        // The last of two names at one tick holds: a phrase's own, before that of one with nothing left there.
        PhraseName[] Moved(IReadOnlyList<PhraseName> names) => Cleaned(names.OrderBy(name => now.ContainsKey(name.At)).Select(name => name with { At = At(name.At) }));
        return With(spans, Cuts.Select(At), Moved(Names), Moved(PartNames), Remembered is { } at ? At(at) : null, ToEnd);
    }

    private static Tick Max(Tick one, Tick other) => one > other ? one : other;

    /// <summary>The phrases an edit leaves, in time order and without what no phrase holds any more.</summary>
    private static OwnPhrases With(IEnumerable<TickSpan> spans, IEnumerable<Tick> cuts, IReadOnlyList<PhraseName> names, IReadOnlyList<PhraseName> partNames, Tick? remembered, bool toEnd) =>
        new OwnPhrases(InOrder(spans), Ordered(cuts), names, partNames, remembered, toEnd).Tidy();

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

    /// <summary>The phrase a part's boundary at <paramref name="at"/> divides, or null when none is there.</summary>
    private OwnPhrase? CutIn(Tick at) => Phrases.FirstOrDefault(phrase => phrase.Span.Onset < at && phrase.Parts.Any(part => part.Span.Onset == at));

    /// <summary>The phrase that ends at <paramref name="at"/> and the one that starts there, one of them or both.</summary>
    private (TickSpan? Ended, TickSpan? Begun) Beside(Tick at)
    {
        TickSpan? ended = Spans.Cast<TickSpan?>().FirstOrDefault(span => span!.Value.End == at);
        TickSpan? begun = Spans.Cast<TickSpan?>().FirstOrDefault(span => span!.Value.Onset == at);
        return ended is null && begun is null ? throw new ArgumentOutOfRangeException(nameof(at), at, "No boundary is there.") : (ended, begun);
    }

    /// <summary>Throws unless <paramref name="to"/> is one of the ticks a boundary may move to, <paramref name="low"/> to <paramref name="high"/>.</summary>
    private static void Within(long low, Tick to, long high)
    {
        if (to.Value < low || to.Value > high)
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