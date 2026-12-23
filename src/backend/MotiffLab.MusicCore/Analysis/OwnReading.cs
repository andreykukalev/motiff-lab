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

    public OwnChord On(TickSpan span) => this with { Span = span };

    /// <summary>The chord once its notes move by <paramref name="semitones"/>, its letter as far as the notes' letters go; one that would take a double accidental is written on the plainer letter.</summary>
    public OwnChord Moved(int semitones)
    {
        var root = SpelledName.On(Root.Step + Transposition.Letters(semitones, Transposition.Moved(0, semitones)), Root.PitchClass + semitones);
        return this with { Root = Math.Abs(root.Alter) <= 1 ? root : KeyReference.Roots.First(plain => plain.PitchClass == root.PitchClass) };
    }

    /// <summary>Whether the two say the same chord, whenever each was set.</summary>
    public bool Says(OwnChord other) => (Root, Quality) == (other.Root, other.Quality);
}

/// <summary>The key the musician says the piece is in from <paramref name="From"/> on, until the next key they named.</summary>
internal sealed record OwnKey(Tick From, MusicalKey Key)
{
    /// <summary>The key once its notes move by <paramref name="semitones"/>, written as the page writes it (<see cref="Transposition.Moved(int, int)"/>).</summary>
    public OwnKey Moved(int semitones) => this with { Key = new MusicalKey(Transposition.Moved(Key.Fifths, semitones), Key.Mode) };
}

/// <summary>A section of the form as the musician marked it, with the name they gave, if any; two may bear one name.</summary>
internal sealed record OwnSection(TickSpan Span, string? Name) : IOwnPlace<OwnSection>
{
    public string? Name { get; } = PieceMetadata.Clean(Name);

    public OwnSection On(TickSpan span) => new(span, Name);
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

    public bool IsEmpty => Chords.Count == 0 && Keys.Count == 0 && Sections.Count == 0;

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

    /// <summary>One key for the whole piece, in the place of every key named before.</summary>
    public OwnReading InKey(MusicalKey key) => this with { Keys = [new OwnKey(Tick.Zero, key)] };

    /// <summary>No key named at <paramref name="from"/>; none at all when it is null.</summary>
    public OwnReading WithoutKey(Tick? from) => this with { Keys = from is { } tick ? [.. Keys.Where(key => key.From != tick)] : [] };

    /// <summary><paramref name="section"/> marked on its place; an older one there gives way.</summary>
    public OwnReading WithSection(OwnSection section) => this with { Sections = OwnPlaces.With(Sections, section) };

    /// <summary>Without <paramref name="section"/>.</summary>
    public OwnReading WithoutSection(OwnSection section) => this with { Sections = [.. Sections.Where(each => each != section)] };

    /// <summary>The reading with each place where <paramref name="span"/> puts it and each key's start where <paramref name="at"/> does: other notes, or a page put in.</summary>
    public OwnReading Placed(Func<TickSpan, TickSpan> span, Func<Tick, Tick> at)
    {
        ArgumentNullException.ThrowIfNull(span);
        ArgumentNullException.ThrowIfNull(at);
        // A key named for the whole piece stays the whole piece's.
        return Of(
            Chords.Select(chord => chord.On(span(chord.Span))),
            Keys.Select(key => key.From == Tick.Zero ? key : key with { From = at(key.From) }),
            Sections.Select(section => section.On(span(section.Span))));
    }

    /// <summary>The reading of the piece shown in another key, <paramref name="semitones"/> away; the piece keeps the one of its own key.</summary>
    public OwnReading Moved(int semitones) => semitones == 0 ? this : this with
    {
        Chords = [.. Chords.Select(chord => chord.Moved(semitones))],
        Keys = [.. Keys.Select(key => key.Moved(semitones))],
    };

    public bool Equals(OwnReading? other) =>
        other is not null && Chords.SequenceEqual(other.Chords) && Keys.SequenceEqual(other.Keys) && Sections.SequenceEqual(other.Sections);

    public override int GetHashCode() => HashCode.Combine(Chords.Count, Keys.Count, Sections.Count);
}