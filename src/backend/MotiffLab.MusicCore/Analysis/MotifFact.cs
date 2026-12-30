using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>How a fact was reached, so the app never presents a guess as something it read.</summary>
public enum FactCertainty
{
    /// <summary>Read or counted directly from the notes or stated by the file.</summary>
    Detected,

    /// <summary>Worked out by a rule from the notes, for example the top line of chords or a key from the pitches.</summary>
    Inferred,

    /// <summary>A rule's best guess on thin or conflicting evidence.</summary>
    Uncertain,

    /// <summary>
    /// A musical reading the notes do not decide, such as that one phrase answers another (decision
    /// record 0013): offered as a reading, never as a measurement, with the facts it rests on in its basis.
    /// </summary>
    Interpretation,
}

/// <summary>The lens a fact belongs to on the Understand screen (N4).</summary>
public enum FactLens
{
    Rhythm,
    Melody,
    Key,

    /// <summary>Repetition and phrasing around the motif (S1-A4).</summary>
    Structure,

    /// <summary>The measurable side of musical character: tempo, density, register, loudness, articulation (S1-A5).</summary>
    Character,

    /// <summary>Chords, the bass line, harmonic rhythm, voicing and shared notes, where notes sound together (S1-A3).</summary>
    Harmony,
}

/// <summary>
/// A place in the score that a fact names or counts, so choosing the fact can highlight it, for
/// example where the motif comes back or which notes are syncopated (#25).
/// </summary>
/// <remarks>
/// A fact that names places one by one, such as recurrences or syncopations, has a place for each;
/// a fact that counts a set of notes, such as the detached notes, has one place for the set. The
/// UI only shows places; it never works them out.
/// </remarks>
/// <param name="Label">The place in a few words, as the fact names it, for example "in bar 2 at the same pitch" or "highest, E5".</param>
/// <param name="Span">
/// For a place that is a stretch of time, such as a bar, a beat, a phrase, a silence or a tempo,
/// that stretch; for any other place, from the first onset of its notes to the end of the last one.
/// </param>
/// <param name="NoteIds">
/// The notes the place refers to, in time order, then by pitch: for a bar or a beat, the notes that
/// start in it. Empty for a stretch of time with no notes of its own, such as a phrase or a silence.
/// </param>
public sealed record FactPlace(string Label, TickSpan Span, IReadOnlyList<string> NoteIds)
{
    /// <summary>A place made of notes, spanning them from the first onset to the last end.</summary>
    internal static FactPlace Of(string label, IEnumerable<Note> notes)
    {
        Note[] ordered = [.. notes.OrderBy(note => note.Span.Onset).ThenBy(note => note.Pitch.MidiNumber).ThenBy(note => note.Id, StringComparer.Ordinal)];
        return new FactPlace(label, TickSpan.FromBounds(ordered[0].Span.Onset, ordered.Max(note => note.Span.End)), [.. ordered.Select(note => note.Id)]);
    }

    /// <summary>
    /// "bars 1–4"; «такты 1–4»: the place's bars in words, said small after its label (v1.16, «Как сыграть»: a place is
    /// named by what happens there, its bars after); null where the label names the place itself.
    /// </summary>
    public string? Bars { get; init; }

    /// <summary>"in E minor", as the label ends, where the place is heard in another key than what it is compared with; null in the same one.</summary>
    internal string? InKey { get; init; }

    public bool Equals(FactPlace? other) =>
        other is not null && Label == other.Label && Span == other.Span && Bars == other.Bars && NoteIds.SequenceEqual(other.NoteIds, StringComparer.Ordinal);

    public override int GetHashCode() => HashCode.Combine(Label, Span, NoteIds.Count);
}

/// <summary>One plain fact about a motif, with how sure it is and why.</summary>
/// <param name="Id">Stable within a motif's analysis, for example "melody.intervals"; explanations cite it.</param>
/// <param name="Text">The fact in a sentence, stating only what was measured.</param>
/// <param name="Basis">Where the fact comes from, and why it is inferred or uncertain when it is.</param>
public sealed record MotifFact(string Id, FactLens Lens, FactCertainty Certainty, string Text, string Basis)
{
    /// <summary>
    /// The places in the score the fact names or counts, in the order the text names them and
    /// otherwise in time order; empty for a fact about the selection as a whole, such as the key or the tempo
    /// when it does not change. Places stay on the device and are not part of the digest.
    /// </summary>
    public IReadOnlyList<FactPlace> Places { get; init; } = [];

    /// <summary>The fact speaks of the whole piece ("not heard anywhere else"), so any note still to check may change it (<see cref="NoteDoubt"/>).</summary>
    internal bool OfWholePiece { get; init; }

    /// <summary>
    /// The fact in one short line for the Insights stream, when <see cref="Text"/> lists what it counts (the notes, the
    /// intervals, the onsets bar by bar): a statement that points at the notes rather than spelling them out, with the
    /// listing kept in <see cref="Text"/> for the fact's Basis. Null when the text is already one short line. It states
    /// nothing the text does not. A brief no shorter than the text is dropped, so a short listing reads in full.
    /// </summary>
    public string? Brief
    {
        get;
        init => field = value is not null && value.Length < Text.Length ? value : null;
    }

    /// <summary>The line the stream shows: the brief when there is one, the text otherwise.</summary>
    public string Claim => Brief ?? Text;

    /// <summary>
    /// "Rests on recognised notes still to check in bar 5." when the fact is built on recognised notes the player has
    /// still to check (<see cref="NoteDoubt"/>, #352); null otherwise.
    /// </summary>
    public string? Doubt { get; init; }

    /// <summary>The doubt for a screen reader, where <see cref="Doubt"/> writes its bars as a screen of version 2.0 does (<see cref="BarText"/>); null where it is said as it is.</summary>
    public string? DoubtSpoken { get; init; }

    /// <summary>The notes under what the musician named, their key or their chords: the fact takes their word there, so no note still to check doubts it (<see cref="NoteDoubt"/>).</summary>
    internal IReadOnlyList<string> Named { get; init; } = [];

    /// <summary>The musician's chords the fact names, where it names only some of those of its place (<see cref="HandFigures"/>, <see cref="OwnInMove"/>).</summary>
    internal IReadOnlyList<OwnChord> OwnChords { get; init; } = [];

    /// <summary>Steps the fact states are counted in a key the musician named, where only the fact knows which bars it counts (<see cref="OwnInMove"/>).</summary>
    internal bool InOwnKey { get; init; }

    /// <summary>What the musician gave that the fact stands on, their chords first (<see cref="OwnSupports"/>, decision record 0046); empty for a fact read from the notes and the file alone.</summary>
    public IReadOnlyList<FactSupport> Supports { get; init; } = [];

    public bool Equals(MotifFact? other) =>
        other is not null
        && Id == other.Id
        && Lens == other.Lens
        && Certainty == other.Certainty
        && Text == other.Text
        && Brief == other.Brief
        && Basis == other.Basis
        && Doubt == other.Doubt
        && DoubtSpoken == other.DoubtSpoken
        && Places.SequenceEqual(other.Places)
        && Supports.SequenceEqual(other.Supports);

    public override int GetHashCode() => HashCode.Combine(Id, Lens, Certainty, Text, Places.Count);
}