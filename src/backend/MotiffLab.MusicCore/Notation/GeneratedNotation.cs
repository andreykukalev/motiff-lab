using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Notation;

/// <summary>
/// Notation generated from shared-model notes, as MEI for the score view to engrave (S1-W7,
/// decision record 0008). Everything in it beyond the notes themselves is inferred: note values on
/// the display grid, voices, spelling and, for a single-track piano part, the staff split.
/// </summary>
/// <param name="Mei">The score as an MEI 5 document. Each note's <c>xml:id</c> is its shared-model id; the pieces of a tied note after the first add <c>-2</c>, <c>-3</c>, ….</param>
/// <param name="Staves">The staves of the original, top to bottom; after any ossia's.</param>
/// <param name="NoteCount">Notes in the input.</param>
/// <param name="ApproximatedNoteCount">Notes whose onset or end moved to the nearest 32nd note to be written.</param>
/// <param name="ShortenedNoteCount">Notes written shorter than they are because more than four voices on one staff would have been needed.</param>
/// <param name="LengthenedNoteCount">Notes written as heard that are held on: to the next note on their staff when the gap was shorter than a quarter, or as long as the pedal kept them sounding.</param>
/// <param name="CutNoteCount">Notes written as heard that end at the next note on their staff, where the pedal or a held key kept them sounding.</param>
/// <param name="GraceNoteCount">Notes written as heard that are grace notes: shorter than a 32nd, just before the next.</param>
/// <param name="WrittenAsHeard">True when the notes were written as heard: on a 16th grid, one line per staff where possible.</param>
internal sealed record GeneratedNotation(
    string Mei,
    IReadOnlyList<NotationStaff> Staves,
    int NoteCount,
    int ApproximatedNoteCount,
    int ShortenedNoteCount,
    int LengthenedNoteCount = 0,
    int CutNoteCount = 0,
    int GraceNoteCount = 0,
    bool WrittenAsHeard = false)
{
    /// <summary>Notes written with an accent because they were played clearly louder than those around them.</summary>
    public int AccentCount { get; init; }

    /// <summary>Dynamics written from how loud the bars were played.</summary>
    public int DynamicCount { get; init; }

    /// <summary>Tempo words ("rit.", "accel.", "a tempo") written where the playing slowed down or sped up.</summary>
    public int TempoWordCount { get; init; }

    /// <summary>Crescendos and diminuendos written where the melody grew louder or softer: hairpins, or "cresc." and "dim." where longer than a bar.</summary>
    public int HairpinCount { get; init; }

    /// <summary>Fermatas written over chords held through a beat far longer than those around it («Для чтения», version 0.5).</summary>
    public int FermataCount { get; init; }

    /// <summary>Metronome marks written over the score, "♩ = 92" or "♩ ≈ 92" (version 0.5.4, <see cref="TempoMarks"/>).</summary>
    public int TempoMarkCount { get; init; }

    /// <summary>Beats written as triplets (three or six notes to the beat), counted per staff.</summary>
    public int TripletCount { get; init; }

    /// <summary>Slurs written where the melody's keys were held into the next note.</summary>
    public int SlurCount { get; init; }

    /// <summary>Times the sustain pedal is written as held, each with "Ped." and "*".</summary>
    public int PedalCount { get; init; }

    /// <summary>
    /// For notes with a source record («Как напечатано», step 1): the bars written where a staff of the original is not
    /// written as the score prints it, because the record does not fit it, so the app wrote it («N тактов записаны
    /// приложением»); null for notes without one.
    /// </summary>
    public int? AppWrittenBarCount { get; init; }

    /// <summary>The bars written, when the notation is an excerpt (decision record 0018, section 4); null for the whole piece.</summary>
    public BarRange? Excerpt { get; init; }

    /// <summary>
    /// The staves engraved above the original, bar for bar, top first: a variation, or the notes as played.
    /// Their staves come before <see cref="Staves"/> in the document; the counts above are the original's.
    /// </summary>
    public IReadOnlyList<GeneratedOssia> Ossias { get; init; } = [];
}

/// <param name="Number">The MEI staff number, from 1 at the top.</param>
/// <param name="Track">The track whose notes the staff shows.</param>
/// <param name="Hand">For a part split into two staves, the hand this staff holds.</param>
/// <param name="IsSplitInferred">True when a part without hands was split at middle C, rather than by imported or confirmed hands.</param>
internal sealed record NotationStaff(int Number, int Track, Clef Clef, Hand? Hand, bool IsSplitInferred);

internal enum Clef
{
    Treble,
    Bass,

    /// <summary>The treble clef with an 8 below, the guitar's: the notes sound an octave lower than written (decision record 0038).</summary>
    Treble8,

    /// <summary>A guitar's tablature: six lines, a string each, the frets written on them (decision record 0038).</summary>
    Tab,

    /// <summary>A rhythm without pitch: one line and a percussion clef (<see cref="RhythmLine"/>, v1.18).</summary>
    Rhythm,
}

/// <summary>Which marks of the playing a score of notes heard in a recording carries, with the tempo that follows the playing.</summary>
internal enum PlayedMarks
{
    /// <summary>«Как сыграно»: dynamics, accents, tempo words, hairpins, slurs and pedal (decision record 0016).</summary>
    All,

    /// <summary>«Для чтения» (version 0.5): only the dynamics that change markedly, marked rit. and accel., and fermatas.</summary>
    Significant,
}