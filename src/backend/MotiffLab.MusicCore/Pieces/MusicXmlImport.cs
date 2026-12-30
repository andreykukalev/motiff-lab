using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Pieces;

/// <summary>
/// Everything Stage 1 keeps from a partwise MusicXML score, on the canonical timeline, with the import report.
/// </summary>
/// <remarks>
/// <see cref="Notes"/> and <see cref="Meter"/> are the shared event model (decision record 0004).
/// The other lists are source facts: each keeps its exact position in quarter notes or its measure
/// next to the canonical time, and says whether a value was assumed.
/// </remarks>
/// <param name="Version">The <c>version</c> attribute of the score, for example "4.0", when given.</param>
/// <param name="Parts">One track per <c>&lt;part&gt;</c>, in file order.</param>
/// <param name="Notes">Shared-model notes in the same order as <paramref name="SourceNotes"/>, with ids n_0001, n_0002, ….</param>
/// <param name="SourceNotes">The sounding notes the shared notes were built from, with their exact source timing.</param>
/// <param name="GraceNotes">Grace notes, flagged and kept apart from <paramref name="Notes"/>: they take no notated time, so they are not played or analysed yet.</param>
/// <param name="Rests">Rests in every part and voice, in time order.</param>
/// <param name="Slurs">Slurs, start and stop paired, in time order (S1-I5).</param>
/// <param name="Repeats">Repeat signs on bar lines, one per position and direction, in time order (S1-I5).</param>
/// <param name="Measures">The measures of the score, aligned across parts.</param>
/// <param name="KeySignatures">Key signatures per part: parts can differ, for example transposing instruments.</param>
/// <param name="End">The end of the piece: the end of the last measure, or of the last note if that is later.</param>
public sealed record MusicXmlImport(
    string? Version,
    IReadOnlyList<MusicXmlPartInfo> Parts,
    IReadOnlyList<Note> Notes,
    IReadOnlyList<MusicXmlNote> SourceNotes,
    IReadOnlyList<MusicXmlGraceNote> GraceNotes,
    IReadOnlyList<MusicXmlRest> Rests,
    IReadOnlyList<MusicXmlSlur> Slurs,
    IReadOnlyList<MusicXmlRepeat> Repeats,
    IReadOnlyList<MusicXmlMeasure> Measures,
    IReadOnlyList<MusicXmlTempoChange> Tempos,
    IReadOnlyList<MusicXmlTimeSignature> TimeSignatures,
    MeterMap Meter,
    IReadOnlyList<MusicXmlKeySignature> KeySignatures,
    Tick End,
    ImportReport Report)
{
    /// <summary>Velocity for notes the score gives no playback dynamics: between mp and mf.</summary>
    public const int DefaultVelocity = 80;

    /// <summary>
    /// The text of the hidden direction (<c>&lt;other-direction print-object="no"&gt;</c>) a scan merge writes in a measure
    /// where no two engines agree on some staff (ADR 0035, section 5): schema-valid MusicXML that every copy of the measure
    /// keeps and no reader shows.
    /// </summary>
    public const string EnginesDisagreeMark = "Motiff Lab scan: engines disagree";

    /// <summary>The measures (<see cref="MusicXmlMeasure.Index"/>, in order) a scan merge marked with <see cref="EnginesDisagreeMark"/>.</summary>
    public IReadOnlyList<int> EnginesDisagree { get; init; } = [];

    /// <summary>
    /// The text of the hidden direction a scan merge writes, as <see cref="EnginesDisagreeMark"/>, in a measure the player
    /// marked as read badly where it took another engine's reading than the one taken before («Как напечатано», step 3).
    /// </summary>
    public const string ReadAgainMark = "Motiff Lab scan: read again from another engine";

    /// <summary>The measures (<see cref="MusicXmlMeasure.Index"/>, in order) a scan merge marked with <see cref="ReadAgainMark"/>.</summary>
    public IReadOnlyList<int> ReadAgain { get; init; } = [];

    /// <summary>
    /// The text of the hidden direction the vector reader writes, as <see cref="EnginesDisagreeMark"/>, in a measure whose
    /// grace notes it read from their printed glyphs (ADR 0029): they are no reason to doubt the bar, as a picture's are.
    /// </summary>
    public const string GraceAsPrintedMark = "Motiff Lab scan: grace notes as printed";

    /// <summary>The measures (<see cref="MusicXmlMeasure.Index"/>, in order) marked with <see cref="GraceAsPrintedMark"/>.</summary>
    public IReadOnlyList<int> GraceAsPrinted { get; init; } = [];

    /// <summary>
    /// The text of the hidden direction the vector reader writes, as <see cref="EnginesDisagreeMark"/>, in a measure it may
    /// have read wrong though its notes add up (ADR 0029): something printed that fits no note, or a staff silent without a rest.
    /// </summary>
    public const string DoubtfulMark = "Motiff Lab scan: may be read wrong";

    /// <summary>The measures (<see cref="MusicXmlMeasure.Index"/>, in order) marked with <see cref="DoubtfulMark"/>.</summary>
    public IReadOnlyList<int> Doubtful { get; init; } = [];

    /// <summary>The bar lines drawn other than single (double, final, heavy), one per position and style, in time order.</summary>
    public IReadOnlyList<MusicXmlBarline> Barlines { get; init; } = [];

    /// <summary>The brackets of the first, second… endings, in time order; none overlaps another.</summary>
    public IReadOnlyList<MusicXmlEnding> Endings { get; init; } = [];

    /// <summary>The words and rehearsal marks written over the music (tempo words, headings, letters), in time order.</summary>
    public IReadOnlyList<MusicXmlText> Texts { get; init; } = [];

    /// <summary>The clefs as the score writes them, on each staff where one takes the place of another, in time order.</summary>
    public IReadOnlyList<MusicXmlClef> Clefs { get; init; } = [];

    /// <summary>
    /// The written notes of the source notes, each chain of tied notes in order, as the score writes them («Как напечатано»,
    /// step 1); none for a chain with a written note the file gave no length.
    /// </summary>
    public IReadOnlyList<MusicXmlWrittenNote> WrittenNotes { get; init; } = [];

    /// <summary>The stretches with no meter written, in time order: free time (<c>senza-misura</c>), a signature that is not read, and a start with no signature; the bars there are assumed.</summary>
    public IReadOnlyList<TickSpan> FreeTime { get; init; } = [];

    /// <summary>The time voices skip without a sign (a <c>&lt;forward&gt;</c> that names its voice), in time order.</summary>
    public IReadOnlyList<MusicXmlSpace> Spaces { get; init; } = [];

    /// <summary>The accents written on the notes, by shared-model note id, for <c>MotifAnalyzer</c> (S1-A1).</summary>
    public IReadOnlyList<AccentMark> AccentMarks =>
        [.. SourceNotes.Zip(Notes)
            .Where(static pair => pair.First.Accent is not null)
            .Select(static pair => new AccentMark(pair.Second.Id, pair.First.Accent!.Value))];
}

/// <param name="Index">Zero-based track index: the position of the <c>&lt;part&gt;</c> in the file.</param>
/// <param name="Id">The part's <c>id</c> attribute, for example "P1".</param>
/// <param name="Staves">The most staves the part declares; 2 for a piano grand staff.</param>
public sealed record MusicXmlPartInfo(int Index, string Id, string? Name, string? InstrumentName, int Staves, int NoteCount)
{
    /// <summary>True when the part is a grand staff, so its notes carry imported hands (S1-I4).</summary>
    public bool HasHands => Staves == 2;
}

/// <summary>A sounding note from a <c>&lt;note&gt;</c> element, or from a chain of notes tied to it.</summary>
/// <param name="MeasureIndex">The measure of the first written note of a tied chain.</param>
/// <param name="NoteIndex">The first written note's position among the notes, rests and grace notes of its measure.</param>
/// <param name="Pitch">Sounding MIDI pitch, after any <c>&lt;transpose&gt;</c> of the part.</param>
/// <param name="Velocity">Playback velocity from <c>dynamics</c>, or the default when <paramref name="IsVelocityAssumed"/>.</param>
/// <param name="Onset">Exact position from the start of the piece, in quarter notes.</param>
/// <param name="Duration">Exact length in quarter notes, across all tied notes; zero only for a note the file gave no length.</param>
/// <param name="IsExact">True when both boundaries landed on canonical ticks without rounding or widening.</param>
/// <param name="WrittenNotes">How many written notes were tied into this one; 1 for a note without ties (S1-I2).</param>
/// <param name="Tuplet">The first written note's tuplet ratio, for example 3:2 for a triplet; null outside tuplets.</param>
/// <param name="Accent">The accent written on the first written note, from <c>&lt;articulations&gt;</c>; null when none is.</param>
public sealed record MusicXmlNote(
    int Track,
    string PartId,
    int MeasureIndex,
    int NoteIndex,
    int Staff,
    string Voice,
    int Pitch,
    int Velocity,
    bool IsVelocityAssumed,
    QuarterFraction Onset,
    QuarterFraction Duration,
    TickSpan Span,
    bool IsExact,
    int WrittenNotes,
    MusicXmlTuplet? Tuplet,
    AccentKind? Accent = null);

/// <summary>One written note of a sounding note: where it lies, on which staff and in which voice, and how it is written.</summary>
/// <param name="SourceNote">The sounding note's index in <see cref="MusicXmlImport.SourceNotes"/>.</param>
/// <param name="Duration">Exact length in quarter notes.</param>
public sealed record MusicXmlWrittenNote(int SourceNote, int MeasureIndex, int NoteIndex, int Staff, string Voice, TickSpan Span, QuarterFraction Duration, MusicXmlWriting Writing);

/// <summary>How a note or rest is written, from its <c>&lt;type&gt;</c>, <c>&lt;dot&gt;</c>, <c>&lt;time-modification&gt;</c>, <c>&lt;stem&gt;</c>, <c>&lt;beam&gt;</c> and tuplet bracket.</summary>
/// <param name="Type">The note value as written, for example "eighth"; null when the file gives none.</param>
/// <param name="Tuplet">The tuplet ratio; null outside tuplets.</param>
public sealed record MusicXmlWriting(string? Type, int Dots, MusicXmlTuplet? Tuplet)
{
    /// <summary>True for a stem written up, false for down; null when the file says neither.</summary>
    public bool? StemUp { get; init; }

    /// <summary>The note's first beam.</summary>
    public MusicXmlBeam Beam { get; init; }

    /// <summary>A tuplet bracket starts on the note (<c>&lt;tuplet type="start"&gt;</c>).</summary>
    public bool TupletStart { get; init; }

    /// <summary>A tuplet bracket stops on the note.</summary>
    public bool TupletStop { get; init; }

    /// <summary>The fermatas over the note or rest and under it.</summary>
    public MusicXmlFermata Fermata { get; init; }

    /// <summary>Written without a sign (<c>print-object="no"</c>), as a rest that only takes the time.</summary>
    public bool IsHidden { get; init; }
}

/// <summary>Where a note's fermatas are written: over it, under it, turned over (<c>type="inverted"</c>), or both, as over a chord of two voices.</summary>
[Flags]
public enum MusicXmlFermata
{
    None = 0,
    Above = 1,
    Below = 2,
}

/// <summary>A clef written on a staff.</summary>
/// <param name="Staff">The staff of the part, from 1 at the top.</param>
/// <param name="Sign">G, F or C.</param>
/// <param name="Line">The staff line it sits on, counted from the bottom.</param>
/// <param name="Octave">How many octaves higher than written the notes sound; negative for lower.</param>
public sealed record MusicXmlClef(Tick At, int Track, int Staff, char Sign, int Line, int Octave);

/// <summary>A note's first beam as written: none, or where the note stands under it.</summary>
public enum MusicXmlBeam
{
    None,
    Begin,
    Continue,
    End,
}

/// <summary>Time a voice skips without a sign: a <c>&lt;forward&gt;</c> that names its voice.</summary>
public sealed record MusicXmlSpace(int Track, int MeasureIndex, int Staff, string Voice, TickSpan Span);

/// <summary>A tuplet ratio from <c>&lt;time-modification&gt;</c>: <paramref name="Actual"/> notes in the time of <paramref name="Normal"/>.</summary>
public sealed record MusicXmlTuplet(int Actual, int Normal);

/// <summary>A grace note: pitched, flagged, and taking no notated time (S1-I2).</summary>
/// <param name="Onset">Exact position in quarter notes: the position of the note it ornaments.</param>
/// <param name="At">The onset on the canonical timeline.</param>
/// <param name="IsSlashed">True for a slashed grace note (acciaccatura), from <c>slash="yes"</c>.</param>
public sealed record MusicXmlGraceNote(
    int Track,
    string PartId,
    int MeasureIndex,
    int NoteIndex,
    int Staff,
    string Voice,
    int Pitch,
    QuarterFraction Onset,
    Tick At,
    bool IsSlashed);

/// <summary>A rest from a <c>&lt;note&gt;</c> element with <c>&lt;rest/&gt;</c>.</summary>
/// <param name="IsMeasureRest">True for a whole-measure rest, from <c>measure="yes"</c>.</param>
public sealed record MusicXmlRest(
    int Track,
    string PartId,
    int MeasureIndex,
    int NoteIndex,
    int Staff,
    string Voice,
    QuarterFraction Onset,
    QuarterFraction Duration,
    TickSpan Span,
    bool IsMeasureRest)
{
    /// <summary>How the rest is written («Как напечатано», step 1); null for a rest built by hand.</summary>
    public MusicXmlWriting? Writing { get; init; }
}

/// <summary>A slur from <c>&lt;notations&gt;&lt;slur&gt;</c>, its start and stop paired by <c>number</c>.</summary>
/// <param name="Number">The slur's <c>number</c> attribute, 1 when not given; a slur inside another has a different number.</param>
/// <param name="MeasureIndex">The measure of the note the slur starts on.</param>
/// <param name="Start">The onset of the note the slur starts on.</param>
/// <param name="Stop">The onset of the note the slur ends on.</param>
public sealed record MusicXmlSlur(int Track, string PartId, int Number, int MeasureIndex, Tick Start, Tick Stop);

/// <summary>A repeat sign from a <c>&lt;barline&gt;</c>. Repeats are not unfolded: notes follow the written order (0006).</summary>
/// <param name="At">The bar line: the start of the measure for a left bar line, its end for a right one.</param>
/// <param name="MeasureIndex">The measure whose bar line carries the sign.</param>
public sealed record MusicXmlRepeat(Tick At, int MeasureIndex, MusicXmlRepeatDirection Direction);

/// <summary>The bracket over the measures of an ending (a volta), from <c>&lt;ending&gt;</c>. Endings are not unfolded, as repeats (0006).</summary>
/// <param name="Span">From the bar line it starts at to the one it stops at.</param>
/// <param name="MeasureIndex">The first measure under it.</param>
/// <param name="Label">What stands under it: the file's own text, else its numbers, "1." or "1, 2."; null when the file gives neither.</param>
/// <param name="IsClosed">True where it ends in a hook (<c>stop</c>); false where it is left open (<c>discontinue</c>).</param>
public sealed record MusicXmlEnding(TickSpan Span, int MeasureIndex, string? Label, bool IsClosed);

/// <summary>A bar line drawn other than single, from <c>&lt;bar-style&gt;</c>, as the score writes it.</summary>
/// <param name="At">The bar line: the start of the measure after it.</param>
/// <param name="MeasureIndex">The measure the bar line starts (the one after a right bar line).</param>
/// <param name="Style">The style as written: "light-light" (a double bar line), "light-heavy" (a final one), "heavy-light", "heavy-heavy", "dashed"….</param>
/// <param name="IsRepeat">True when the bar line also carries a repeat sign.</param>
public sealed record MusicXmlBarline(Tick At, int MeasureIndex, string Style, bool IsRepeat)
{
    /// <summary>Two thin lines: the end of a section.</summary>
    public bool IsDouble => Style is "light-light" or "heavy-heavy";

    /// <summary>A thin and a thick line without a repeat: the end of a piece or a movement.</summary>
    public bool IsFinal => Style == "light-heavy" && !IsRepeat;
}

/// <summary>A text written over the music: a <c>&lt;words&gt;</c> direction (a tempo word, a heading) or a <c>&lt;rehearsal&gt;</c> mark.</summary>
/// <param name="IsBold">True for words in bold (<c>font-weight="bold"</c>), as titles and tempo marks are set; expression marks are not.</param>
public sealed record MusicXmlText(Tick At, int Track, int MeasureIndex, string Text, bool IsRehearsal, bool IsBold = false);

public enum MusicXmlRepeatDirection
{
    /// <summary>Start of a repeated section.</summary>
    Forward,

    /// <summary>End of a repeated section: play again from the forward repeat, or from the start.</summary>
    Backward,
}

/// <param name="Index">Zero-based position of the <c>&lt;measure&gt;</c> in each part.</param>
/// <param name="Number">The <c>number</c> label as written; it can repeat or be non-numeric.</param>
/// <param name="IsImplicit">True for <c>implicit="yes"</c>: a pickup or split bar left out of the score's numbering.</param>
/// <param name="Start">Exact start in quarter notes.</param>
/// <param name="Span">Canonical span: the longest content of the measure across parts.</param>
public sealed record MusicXmlMeasure(int Index, string? Number, bool IsImplicit, QuarterFraction Start, TickSpan Span);

/// <param name="QuarterNotesPerMinute">Tempo as quarter notes per minute, from <c>&lt;sound tempo&gt;</c> or a metronome mark.</param>
/// <param name="IsAssumed">True for the 120 BPM default when the score sets no tempo at its start.</param>
public sealed record MusicXmlTempoChange(Tick At, int MeasureIndex, decimal QuarterNotesPerMinute, bool IsAssumed)
{
    public const decimal DefaultQuarterNotesPerMinute = 120;

    public int MicrosecondsPerQuarter => (int)Math.Round(60_000_000m / QuarterNotesPerMinute, MidpointRounding.AwayFromZero);

    /// <summary>Notated when the score states it, assumed for the default (version 0.5.4).</summary>
    public TempoSource Source => IsAssumed ? TempoSource.Assumed : TempoSource.Notated;
}

/// <param name="Denominator">Note value of the beat as a power of two, 1–128.</param>
/// <param name="IsAssumed">True for the 4/4 default when the score has no time signature at its start.</param>
public sealed record MusicXmlTimeSignature(Tick At, int MeasureIndex, int Numerator, int Denominator, bool IsAssumed);

/// <param name="Fifths">Sharps (positive) or flats (negative).</param>
/// <param name="Mode">The <c>&lt;mode&gt;</c> as written, for example "major" or "minor"; null when not given.</param>
public sealed record MusicXmlKeySignature(Tick At, int Track, int MeasureIndex, int Fifths, string? Mode);