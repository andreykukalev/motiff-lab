using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>The chord the musician says sounds on a place (brief 4.7.17), its root on the letter they chose.</summary>
/// <param name="At">When they set it.</param>
internal sealed record OwnChord(TickSpan Span, SpelledName Root, ChordQuality Quality, DateTimeOffset At) : IOwnPlace<OwnChord>
{
    /// <summary>The chord as the analysis reads one.</summary>
    public ChordLabel Chord => new(Root.PitchClass, Quality);

    /// <summary>The symbol with the root as the musician wrote it, whatever the key: "E", "B♭m".</summary>
    public string Symbol => SymbolOf(Chord);

    /// <summary>The symbol of the plainer chord a move names it by (<see cref="ChordProgressions.Triad"/>), on the same letter.</summary>
    public string SymbolOf(ChordLabel plainer) => $"{Root.Letter}{ChordReference.Suffix(plainer.Type)}";

    public OwnHome? Home { get; init; }

    public OwnChord On(TickSpan span) => From(null, span);

    public OwnChord From(OwnHome? home, TickSpan span) => this with { Span = span, Home = home };

    /// <summary>The chord once its notes move by <paramref name="semitones"/> and their letters by <paramref name="letters"/>; one that would take a double accidental is written on the plainer letter.</summary>
    public OwnChord Moved(int semitones, int letters)
    {
        var root = SpelledName.On(Root.Step + letters, Root.PitchClass + semitones);
        return this with { Root = Math.Abs(root.Alter) <= 1 ? root : KeyReference.Roots.First(plain => plain.PitchClass == root.PitchClass) };
    }

    /// <summary>Whether the two say the same chord, whenever each was set.</summary>
    public bool Says(OwnChord other) => (Root, Quality) == (other.Root, other.Quality);
}

/// <summary>The key the musician says the piece is in from <paramref name="From"/> on, until the next key they named.</summary>
internal sealed record OwnKey(Tick From, MusicalKey Key) : IOwnWord
{
    /// <summary>Where it was set and held.</summary>
    public OwnHome? Home { get; init; }

    /// <summary>The key once its notes move by <paramref name="semitones"/>, written as the page writes it (<see cref="Transposition.Moved(int, int)"/>).</summary>
    public OwnKey Moved(int semitones) => this with { Key = new MusicalKey(Transposition.Moved(Key.Fifths, semitones), Key.Mode) };
}

/// <summary>A section of the form as the musician marked it, with the name they gave, if any; two may bear one name.</summary>
internal sealed record OwnSection(TickSpan Span, string? Name) : IOwnPlace<OwnSection>
{
    public string? Name { get; } = PieceMetadata.Clean(Name);

    public OwnHome? Home { get; init; }

    public OwnSection On(TickSpan span) => new(span, Name);

    public OwnSection From(OwnHome? home, TickSpan span) => new(span, Name) { Home = home };
}

/// <summary>
/// How the musician reads the piece where the app read it otherwise or could not (brief 4.6.4, 4.7.17, rule 19; decision
/// record 0046): the chords they set, the keys they named and the sections they marked. The one model of it: the project
/// keeps it, only the musician changes it, and every fact that stands on a chord, a key or a section reads it before the
/// app's own reading, which stays as it was and is there again once theirs is taken away. The meter they say the page
/// prints is a mark on the scan (<see cref="Import.Scan.ReadingMark"/>), the tempo the project's own; neither is kept twice.
/// </summary>
/// <remarks>Chords and sections are in time order and never overlap (<see cref="OwnPlaces"/>); keys are in time order, one at a tick. Pure.</remarks>
internal sealed record OwnReading
{
    private OwnReading(IReadOnlyList<OwnChord> chords, IReadOnlyList<OwnKey> keys, IReadOnlyList<OwnSection> sections)
    {
        Chords = chords;
        Keys = keys;
        Sections = sections;
    }

    /// <summary>A piece the musician has said nothing of.</summary>
    public static OwnReading None { get; } = new([], [], []);

    public IReadOnlyList<OwnChord> Chords { get; private init; }

    public IReadOnlyList<OwnKey> Keys { get; private init; }

    public IReadOnlyList<OwnSection> Sections { get; private init; }

    /// <summary>
    /// The chords, keys and sections (<see cref="OwnChord"/>, <see cref="OwnKey"/>, <see cref="OwnSection"/>) set on bars of
    /// other Notes that the working ones have not, each where it was set: kept, and read by nothing, until Notes with those
    /// bars work again (<see cref="FollowedReading"/>).
    /// </summary>
    public IReadOnlyList<IOwnWord> Waiting { get; init; } = [];

    public bool IsEmpty => Chords.Count == 0 && Keys.Count == 0 && Sections.Count == 0 && Waiting.Count == 0;

    /// <summary>The chord the musician set where <paramref name="at"/> lies; null where they set none.</summary>
    public OwnChord? ChordAt(Tick at) => Chords.FirstOrDefault(chord => chord.Span.Contains(at));

    /// <summary>The name of the section that holds <paramref name="span"/> whole; null where there is none or it has no name.</summary>
    public string? NameOf(TickSpan span) => Sections.FirstOrDefault(section => section.Span.Onset <= span.Onset && span.End <= section.Span.End)?.Name;

    /// <summary>The reading from what a file, another copy or other notes hold, in any order; places that overlap are parted (<see cref="OwnPlaces.InOrder"/>), of two keys at one tick the last stays.</summary>
    public static OwnReading Of(IEnumerable<OwnChord> chords, IEnumerable<OwnKey> keys, IEnumerable<OwnSection> sections) => new(
        OwnPlaces.InOrder(chords),
        [.. keys.GroupBy(static key => key.From).Select(static same => same.Last()).OrderBy(static key => key.From)],
        OwnPlaces.InOrder(sections));

    /// <summary>The key the musician named that holds at <paramref name="at"/>, or null.</summary>
    public OwnKey? KeyAt(Tick at) => Keys.LastOrDefault(key => key.From <= at);

    /// <summary>The key of a place that starts at <paramref name="at"/> as the motif analysis takes one: the musician's where they named one, else the file's signature in force there.</summary>
    public KeySignature? SignatureAt(Tick at, IEnumerable<KeySignature> keys) =>
        KeyAt(at) is { } named ? new KeySignature(named.From, named.Key.Fifths, named.Key.Mode) { Own = true } : KeySignature.InForce(keys, at);

    /// <summary>The section of the musician's that holds <paramref name="at"/>, or null.</summary>
    public OwnSection? SectionAt(Tick at) => Sections.FirstOrDefault(section => section.Span.Contains(at));

    /// <summary><paramref name="chord"/> set on its place; an older one there gives way.</summary>
    public OwnReading WithChord(OwnChord chord) => this with { Chords = OwnPlaces.With(Chords, chord) };

    /// <summary>No chord of the musician's on <paramref name="span"/>: the app's reading is there again.</summary>
    public OwnReading WithoutChords(TickSpan span) => this with { Chords = OwnPlaces.Without(Chords, span) };

    /// <summary><paramref name="key"/> named from its tick on, in the place of one named at the same tick.</summary>
    public OwnReading WithKey(OwnKey key) => this with { Keys = [.. Keys.Where(each => each.From != key.From).Append(key).OrderBy(static each => each.From)] };

    /// <summary>One key for the whole piece, in the place of every key named before, one that waits too.</summary>
    public OwnReading InKey(MusicalKey key) => WithoutKey(null) with { Keys = [new OwnKey(Tick.Zero, key)] };

    /// <summary>No key named at <paramref name="from"/>; none at all when it is null.</summary>
    public OwnReading WithoutKey(Tick? from) => from is { } tick
        ? this with { Keys = [.. Keys.Where(key => key.From != tick)] }
        : this with { Keys = [], Waiting = [.. Waiting.Where(static word => word is not OwnKey)] };

    /// <summary>The reading once the Notes that are <paramref name="gone"/> are deleted: what waits with them goes with them, what of theirs is found stays where it lies.</summary>
    public OwnReading WithoutNotes(Func<string, bool> gone)
    {
        T Settled<T>(T word, Func<T, T> here)
            where T : IOwnWord => word.Home is { } home && gone(home.Notes) ? here(word) : word;
        return this with
        {
            Chords = [.. Chords.Select(chord => Settled(chord, static each => each.On(each.Span)))],
            Keys = [.. Keys.Select(key => Settled(key, static each => each with { Home = null }))],
            Sections = [.. Sections.Select(section => Settled(section, static each => each.On(each.Span)))],
            Waiting = [.. Waiting.Where(word => !gone(word.Home!.Notes))],
        };
    }

    /// <summary><paramref name="section"/> marked on its place; an older one there gives way.</summary>
    public OwnReading WithSection(OwnSection section) => this with { Sections = OwnPlaces.With(Sections, section) };

    /// <summary>A section started at <paramref name="at"/>, up to the next start or the piece's <paramref name="end"/>; the one it starts in ends there. One that starts there already stays.</summary>
    public OwnReading WithSectionFrom(Tick at, Tick end) => Sections.Any(section => section.Span.Onset == at)
        ? this
        : WithSection(new OwnSection(TickSpan.FromBounds(at, Sections.FirstOrDefault(section => section.Span.Onset > at)?.Span.Onset ?? end), null));

    /// <summary>
    /// The edge of a section moved from <paramref name="from"/> to <paramref name="to"/>, with the one that ends or starts there too; null where no
    /// section has an edge there, or it would leave one of them empty or go over another, or past the piece's <paramref name="end"/>.
    /// </summary>
    public OwnReading? WithEdge(Tick from, Tick to, Tick end)
    {
        OwnSection? before = Sections.FirstOrDefault(section => section.Span.End == from), after = Sections.FirstOrDefault(section => section.Span.Onset == from);
        OwnSection[] others = [.. Sections.Where(section => section != before && section != after)];
        bool fits = to <= end && (before is not null || after is not null)
            && (before is null || to > before.Span.Onset) && (after is null || to < after.Span.End)
            && !others.Any(section => section.Span.Overlaps(TickSpan.FromBounds(from < to ? from : to, from < to ? to : from)));
        return !fits ? null : this with
        {
            Sections = OwnPlaces.InOrder([.. others,
                .. before is null ? (OwnSection[])[] : [before.On(TickSpan.FromBounds(before.Span.Onset, to))],
                .. after is null ? (OwnSection[])[] : [after.On(TickSpan.FromBounds(to, after.Span.End))]]),
        };
    }

    /// <summary>Without <paramref name="section"/>.</summary>
    public OwnReading WithoutSection(OwnSection section) => this with { Sections = [.. Sections.Where(each => each != section)] };

    /// <summary>
    /// The reading of the piece shown in another key, <paramref name="semitones"/> away and written as <paramref name="spelling"/>
    /// writes the notes (null when nothing moved); the piece keeps the one of its own key.
    /// </summary>
    public OwnReading Moved(int semitones, TransposedSpelling? spelling) => spelling is null ? this : this with
    {
        Chords = [.. Chords.Select(chord => chord.Moved(semitones, spelling.LettersAt(chord.Span.Onset)))],
        Keys = [.. Keys.Select(key => key.Moved(semitones))],
    };

    public bool Equals(OwnReading? other) =>
        other is not null && Chords.SequenceEqual(other.Chords) && Keys.SequenceEqual(other.Keys) && Sections.SequenceEqual(other.Sections) && Waiting.SequenceEqual(other.Waiting);

    public override int GetHashCode() => HashCode.Combine(Chords.Count, Keys.Count, Sections.Count, Waiting.Count);
}