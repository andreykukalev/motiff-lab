using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import.Midi;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Import;

/// <summary>Which import raised a Check flag.</summary>
public enum CheckSource
{
    Scan,
    Transcription,

    /// <summary>A performance compared with a recognised scan (0022, section 6).</summary>
    Performance,
}

/// <summary>
/// Why a bar is worth checking (0018, section 9): the scan checks of 0011 and the doubts of a
/// transcription (preparation item 12), one list so the Check layer reads them the same way.
/// </summary>
public enum CheckReason
{
    /// <summary>The notes add up to more than the time signature allows (scan).</summary>
    BarTooLong,

    /// <summary>The notes add up to less than the time signature (scan).</summary>
    BarTooShort,

    /// <summary>The two hands do not add up to the same length (scan).</summary>
    StavesDiffer,

    /// <summary>A note is outside the piano's range (scan).</summary>
    OutOfPianoRange,

    /// <summary>The bar has grace notes, which are often misread (scan).</summary>
    GraceNotes,

    /// <summary>The bar lies where two parts of a long recording were joined (transcription).</summary>
    PartSeam,

    /// <summary>The tempo worked out from the playing fits the bar poorly (transcription).</summary>
    TempoUncertain,

    /// <summary>Many notes close together, where a transcription often hears extra ones (transcription).</summary>
    DenseCluster,

    /// <summary>The hands were guessed from the pitches alone (transcription).</summary>
    HandsGuessed,

    /// <summary>A performance plays a hand's notes an octave away over two bars or more: an octave clef may be lost (performance, 0022).</summary>
    RecordingOctave,

    /// <summary>A performance plays a bar the scan read too long or short in the meter's length (performance, 0022).</summary>
    RecordingBarLength,

    /// <summary>The bar is on a page the scan server's report calls poor (scan, version 0.4, within version 15).</summary>
    PageQuality,

    /// <summary>No two of the engines that read the page agree on some staff of the bar (scan, version 1.3, within version 17; ADR 0035).</summary>
    EnginesDisagree,

    /// <summary>
    /// A correction the player made on an earlier reading of the same pages that the new reading gives neither as the
    /// player found it nor as they corrected it (scan, «Как напечатано» step 2, version 1.5, within version 17): it stays on
    /// the earlier reading, beside these notes, and the player decides.
    /// </summary>
    CorrectionUnfit,

    /// <summary>
    /// A mark «что не так» the player made on an earlier reading of the same pages that the new reading could not take: its
    /// bar is not there, or the reading has no such staff or clef (scan, «Как напечатано» step 3, version 1.6, project file
    /// 18). The mark stays on the notes; the player checks the bar.
    /// </summary>
    MarkUnfit,

    /// <summary>
    /// A bar the player marked as read badly, which the new reading of its page takes from another engine than the one taken
    /// before (scan, «Как напечатано» step 3, version 1.6, project file 18): the player compares it with the page and the
    /// engines' other readings.
    /// </summary>
    ReadAgain,

    /// <summary>
    /// A seam of the frame taken from the piece's Notes (decision record 0037, section 3; project file 20): from this bar
    /// the bars follow the recording, «вне опоры» (transcription).
    /// </summary>
    ReferenceLeft,

    /// <summary>A seam of the frame taken from the piece's Notes (0037; project file 20): from this bar the bars follow the Notes again (transcription).</summary>
    ReferenceBack,

    /// <summary>
    /// The bars taken from the piece's Notes jump here (0037; project file 20): the performer repeated or skipped music, so
    /// the Notes' bar numbers go back or forward (transcription).
    /// </summary>
    ReferenceJump,
}

/// <summary>
/// One Check flag (0018, section 9; preparation item 6): a bar, why it is doubtful, which import said so, and
/// whether the player has resolved it. One shape for scans and transcriptions; the Check layer shows the open
/// flags and disappears when every flag is resolved.
/// </summary>
/// <param name="Bar">The bar number, as the workspace shows it.</param>
public sealed record CheckFlag(int Bar, CheckSource Source, CheckReason Reason, bool Resolved)
{
    public int Bar { get; } = Bar >= 0 ? Bar : throw new ArgumentOutOfRangeException(nameof(Bar), Bar, "A bar number is not negative.");

    /// <summary>
    /// The flags of a scan's check, one per flagged bar and reason, resolved where the player confirmed the bar. A bar on a
    /// poor page (<see cref="ScanFlag.PageQuality"/>, from the page reports the check was given) raises
    /// <see cref="CheckReason.PageQuality"/>, a value of the project file since version 0.4 that a build before it keeps
    /// whole as an unknown flag (S6); a bar a scan merge marked (<see cref="ScanFlag.EnginesDisagree"/>) raises
    /// <see cref="CheckReason.EnginesDisagree"/>, a value since version 1.3 (Andrei, 2026-11-24), kept so by a build before it.
    /// </summary>
    public static IReadOnlyList<CheckFlag> FromScan(ScanCheck check, IReadOnlyCollection<int> confirmedBars)
    {
        ArgumentNullException.ThrowIfNull(check);
        ArgumentNullException.ThrowIfNull(confirmedBars);
        return [.. check.Flagged.SelectMany(bar => bar.Flags
            .Select(flag => new CheckFlag(bar.Bar, CheckSource.Scan, Of(flag), confirmedBars.Contains(bar.Bar))))];
    }

    /// <summary>The most bars flagged for one reason in a transcription; beyond it the reason says nothing about a bar in particular.</summary>
    internal const double MostFlaggedShare = 0.25;

    /// <summary>An onset further than this from the 16th and the triplet-8th grids sits badly in its bar: a 64th.</summary>
    internal const long OffGridTicks = CanonicalTime.TicksPerQuarter / 16;

    /// <summary>The fewest onsets a bar needs before its fit to the tempo says anything.</summary>
    internal const int FewestOnsetsForTempo = 4;

    /// <summary>The share of a bar's onsets off the grids that makes its tempo doubtful.</summary>
    internal const double OffGridShare = 0.5;

    /// <summary>A cluster: this many separate onsets within a 16th…</summary>
    public const int ClusterOnsets = 4;

    /// <summary>…or this many notes starting together, each a second above the next, where a transcription often hears extra notes.</summary>
    public const int ClusterSeconds = 3;

    /// <summary>A hand inferred with less confidence than this was guessed from the pitch alone (<see cref="HandInference"/>).</summary>
    internal const double GuessedHandConfidence = 0.6;

    /// <summary>The fewest notes with a guessed hand that flag a bar.</summary>
    internal const int FewestGuessedHands = 2;

    /// <summary>
    /// The doubts of a transcription (0018, section 9; preparation item 12), one flag per bar and reason, all open:
    /// where two parts of a long recording were joined (<see cref="TranscriptionOrigin.Seams"/>), where the tempo
    /// worked out from the playing fits the bar poorly (onsets off the 16th and triplet-8th grids), where notes
    /// crowd together (onsets closer than a 16th, or seconds struck at once), and where the hands were guessed. A
    /// reason that would flag more than a quarter of the bars is left out, since it then says nothing about a bar.
    /// Deterministic: the same notes give the same flags.
    /// </summary>
    /// <param name="origin">The transcription's origin: its seams and whether bars were worked out.</param>
    /// <param name="engineMidi">The engine's MIDI, the project's source, on the recording's clock.</param>
    /// <param name="piece">The piece as opened: on the bars worked out, if any, with the notes marked detected.</param>
    public static IReadOnlyList<CheckFlag> FromTranscription(TranscriptionOrigin origin, byte[] engineMidi, ImportedPiece piece)
    {
        ArgumentNullException.ThrowIfNull(origin);
        ArgumentNullException.ThrowIfNull(engineMidi);
        ArgumentNullException.ThrowIfNull(piece);

        Note[] notes = [.. piece.Notes.OrderBy(note => note.Span.Onset).ThenBy(note => note.Pitch.MidiNumber).ThenBy(note => note.Id, StringComparer.Ordinal)];
        int barCount = Math.Max(1, piece.Meter.BarsBefore(piece.End).Count());
        int BarOf(Tick tick) => piece.Meter.BarAt(tick).Number;

        var flags = new List<CheckFlag>();
        void Add(CheckReason reason, IEnumerable<int> bars, bool always = false)
        {
            int[] flagged = [.. bars.Distinct().Order()];
            if (always || flagged.Length <= Math.Max(1, (int)(barCount * MostFlaggedShare)))
            {
                flags.AddRange(flagged.Select(bar => new CheckFlag(bar, CheckSource.Transcription, reason, false)));
            }
        }

        // Seams: the bars of the last note before and the first note after each, found by id in the engine's notes.
        if (origin.Seams.Count > 0 && notes.Length > 0)
        {
            MidiImport engine = MidiImporter.Import(engineMidi);
            var onsets = notes.ToDictionary(note => note.Id, note => note.Span.Onset, StringComparer.Ordinal);
            Note[] heard = [.. engine.Notes.Where(note => onsets.ContainsKey(note.Id)).OrderBy(note => note.Span.Onset).ThenBy(note => note.Id, StringComparer.Ordinal)];
            var seamBars = new List<int>();
            foreach (long milliseconds in origin.Seams)
            {
                Tick at = TickAt(engine.Tempos, milliseconds * 1000);
                Note? before = heard.LastOrDefault(note => note.Span.Onset < at);
                Note? after = heard.FirstOrDefault(note => note.Span.Onset >= at);
                seamBars.AddRange(new[] { before, after }.OfType<Note>().Select(note => BarOf(onsets[note.Id])));
            }

            // A seam is a fact about the recording, not a statistic: every one is flagged.
            Add(CheckReason.PartSeam, seamBars, always: true);
        }

        // The tempo: only bars worked out from the playing have a fit to judge.
        if (piece.Bars is not null)
        {
            Add(CheckReason.TempoUncertain, notes
                .GroupBy(note => BarOf(note.Span.Onset))
                .Where(bar => OffGrid(bar.Select(note => note.Span.Onset).Distinct().ToArray(), piece.Meter))
                .Select(bar => bar.Key));
        }

        // The seams of a frame from the Notes are facts of the frame, as the seams of the parts: every one is flagged.
        if (piece.Bars is { Reference: { } reference } frame)
        {
            foreach (CheckReason seam in new[] { CheckReason.ReferenceLeft, CheckReason.ReferenceBack, CheckReason.ReferenceJump })
            {
                Add(seam, ReferenceSeams(reference, seam).Select(index => FirstFrameBar(frame) + index), always: true);
            }
        }

        Add(CheckReason.DenseCluster, Clusters(notes).Select(BarOf));

        Add(CheckReason.HandsGuessed, notes
            .Where(note => note.Hand is { Attribution: { Provenance: Provenance.Inferred, Confidence: < GuessedHandConfidence } })
            .GroupBy(note => BarOf(note.Span.Onset))
            .Where(bar => bar.Count() >= FewestGuessedHands)
            .Select(bar => bar.Key));

        return [.. flags.OrderBy(flag => flag.Bar).ThenBy(flag => flag.Reason)];
    }

    /// <summary>
    /// The written bars, counted from the first (<see cref="GridReference.Numbers"/>), where a frame from the Notes has a seam
    /// of the kind: the bars leave the Notes («вне опоры» after a bar of the Notes), come back to them, or go on in the Notes
    /// from another bar than the next (a repeat or a skip; a bar the performer inserted is no jump).
    /// </summary>
    private static IEnumerable<int> ReferenceSeams(GridReference reference, CheckReason seam)
    {
        IReadOnlyList<GridBarNumber> numbers = reference.Numbers;
        for (int i = 1; i < numbers.Count; i++)
        {
            (int? before, int? now) = (numbers[i - 1].Printed, numbers[i].Printed);
            bool found = seam switch
            {
                CheckReason.ReferenceLeft => before is not null && now is null,
                CheckReason.ReferenceBack => before is null && now is not null,
                _ => before is not null && now is not null && numbers[i].Inserted == 0 && now != before + 1,
            };
            if (found)
            {
                yield return i;
            }
        }
    }

    /// <summary>Whether most of a bar's onsets sit off both the 16th and the triplet-8th grids.</summary>
    private static bool OffGrid(Tick[] onsets, MeterMap meter)
    {
        if (onsets.Length < FewestOnsetsForTempo)
        {
            return false;
        }

        long sixteenth = CanonicalTime.TicksPerQuarter / 4, tripletEighth = CanonicalTime.TicksPerQuarter / 3;
        int off = onsets.Count(onset =>
        {
            Bar bar = meter.BarAt(onset);
            long origin = bar.Origin;
            long from = onset.Value - origin;
            return Distance(from, sixteenth) > OffGridTicks && Distance(from, tripletEighth) > OffGridTicks;
        });
        return off >= onsets.Length * OffGridShare;
    }

    private static long Distance(long value, long step)
    {
        long rest = ((value % step) + step) % step;
        return Math.Min(rest, step - rest);
    }

    /// <summary>Where notes crowd: the first onset of every run of <see cref="ClusterOnsets"/> onsets within a 16th, and every onset with seconds struck together.</summary>
    private static IEnumerable<Tick> Clusters(Note[] notes)
    {
        long sixteenth = CanonicalTime.TicksPerQuarter / 4;
        Tick[] onsets = [.. notes.Select(note => note.Span.Onset).Distinct().Order()];
        for (int i = 0; i + ClusterOnsets - 1 < onsets.Length; i++)
        {
            if (onsets[i + ClusterOnsets - 1].Value - onsets[i].Value < sixteenth)
            {
                yield return onsets[i];
            }
        }

        foreach (IGrouping<Tick, Note> chord in notes.GroupBy(note => note.Span.Onset))
        {
            int[] pitches = [.. chord.Select(note => note.Pitch.MidiNumber).Distinct().Order()];
            // A run of notes each a second (one or two semitones) above the one below.
            int run = 1;
            for (int i = 1; i < pitches.Length && run < ClusterSeconds; i++)
            {
                run = pitches[i] - pitches[i - 1] <= 2 ? run + 1 : 1;
            }

            if (run >= ClusterSeconds)
            {
                yield return chord.Key;
            }
        }
    }

    /// <summary>The tick of the engine's MIDI at a time in the recording, through its tempo changes.</summary>
    private static Tick TickAt(IReadOnlyList<MidiTempoChange> tempos, long microseconds)
    {
        long at = 0, elapsed = 0, perQuarter = MidiTempoChange.DefaultMicrosecondsPerQuarter;
        foreach (MidiTempoChange tempo in tempos.OrderBy(tempo => tempo.At))
        {
            long next = elapsed + ((tempo.At.Value - at) * perQuarter / CanonicalTime.TicksPerQuarter);
            if (next > microseconds)
            {
                break;
            }

            (at, elapsed, perQuarter) = (tempo.At.Value, next, tempo.MicrosecondsPerQuarter);
        }

        return new Tick(at + ((microseconds - elapsed) * CanonicalTime.TicksPerQuarter / perQuarter));
    }

    /// <summary>
    /// The reason as the Check layer says it, in the language; a seam of the frame from the Notes with its bar, and a jump with
    /// the Notes' numbers either side when <paramref name="heard"/> (the transcription of the notes flagged, with its frame) is given.
    /// </summary>
    public string Describe(Words words, TranscriptionOrigin? heard = null) => Reason switch
    {
        CheckReason.ReferenceLeft => words.Say("import.checkFlag.seamOfTheReferenceFrom", ("bar", Bar)),
        // The first stretch on the Notes after free playing is no return to them: «снова» only when one came before (lead, з-5).
        CheckReason.ReferenceBack when FirstOnTheNotes(heard?.Bars) => words.Say("import.checkFlag.referenceFromBarTheBars", ("bar", Bar)),
        CheckReason.ReferenceBack => words.Say("import.checkFlag.seamOfTheReferenceFromBar", ("bar", Bar)),
        CheckReason.ReferenceJump when JumpIn(heard?.Bars) is var (from, to) => words.Say("import.checkFlag.jumpInTheNotesBar", ("text", from.Text(words)), ("text2", to.Text(words))),
        _ => Describe(Reason, words),
    };

    /// <summary>Whether no written bar before this one followed the Notes, as the grid's frame numbers them; false without a frame.</summary>
    private bool FirstOnTheNotes(BarGrid? bars) =>
        bars is { Reference: { } reference } && Bar - FirstFrameBar(bars) is var index && index >= 1 && index <= reference.Numbers.Count
        && reference.Numbers.Take(index).All(number => number.Printed is null);

    /// <summary>The Notes' numbers of the written bar before this one and of this one, as the grid's frame numbers them from its first bar; null without a frame.</summary>
    private (GridBarNumber From, GridBarNumber To)? JumpIn(BarGrid? bars) =>
        bars is { Reference: { } reference } && Bar - FirstFrameBar(bars) is var index && index >= 1 && index < reference.Numbers.Count
            ? (reference.Numbers[index - 1], reference.Numbers[index])
            : null;

    /// <summary>
    /// The written bar of index 0 in a frame's numbers (<see cref="GridReference.Numbers"/>, one a written bar from the
    /// grid's first): 0 after the grid's pickup, else 1, as the meter the grid lays (<c>MeterMap.FirstBarNumber</c>). The
    /// one rule between a seam's index and its flag's bar, both ways.
    /// </summary>
    private static int FirstFrameBar(BarGrid bars) => bars.HasPickup ? 0 : 1;

    /// <summary>
    /// Whether the flag doubts the notes themselves (their pitch, onset or length), so what is read from them rests on notes
    /// to check (#352): every reason but <see cref="CheckReason.HandsGuessed"/>, which doubts only the hand that plays them.
    /// </summary>
    public bool DoubtsNotes => Reason != CheckReason.HandsGuessed;

    /// <summary>The bars whose recognised notes are still to check: those with an open flag that doubts the notes (<see cref="DoubtsNotes"/>), in order.</summary>
    public static IReadOnlyList<int> DoubtfulBars(IEnumerable<CheckFlag>? flags) =>
        [.. (flags ?? []).Where(static flag => !flag.Resolved && flag.DoubtsNotes).Select(static flag => flag.Bar).Distinct().Order()];

    /// <summary>The bars the player said look right: flagged, every flag on them resolved, in order.</summary>
    public static IReadOnlyList<int> CheckedBars(IEnumerable<CheckFlag>? flags) =>
        [.. (flags ?? []).GroupBy(static flag => flag.Bar).Where(static bar => bar.All(static flag => flag.Resolved)).Select(static bar => bar.Key).Order()];

    public static string Describe(CheckReason reason, Words words) => reason switch
    {
        CheckReason.BarTooLong => ScanBar.Describe(ScanFlag.BarTooLong, words),
        CheckReason.BarTooShort => ScanBar.Describe(ScanFlag.BarTooShort, words),
        CheckReason.StavesDiffer => ScanBar.Describe(ScanFlag.StavesDiffer, words),
        CheckReason.OutOfPianoRange => ScanBar.Describe(ScanFlag.OutOfPianoRange, words),
        CheckReason.GraceNotes => ScanBar.Describe(ScanFlag.GraceNotes, words),
        CheckReason.PageQuality => ScanBar.Describe(ScanFlag.PageQuality, words),
        CheckReason.PartSeam => words.Say("import.checkFlag.twoPartsOfTheRecording"),
        CheckReason.TempoUncertain => words.Say("import.checkFlag.theTempoWorkedOutFrom"),
        CheckReason.DenseCluster => words.Say("import.checkFlag.manyNotesSoundCloseTogether"),
        CheckReason.HandsGuessed => words.Say("import.checkFlag.theHandsInThisBar"),
        CheckReason.RecordingOctave => words.Say("import.checkFlag.theRecordingPlaysTheseNotes"),
        CheckReason.RecordingBarLength => words.Say("import.checkFlag.theRecordingPlaysThisBar"),
        CheckReason.EnginesDisagree => ScanBar.Describe(ScanFlag.EnginesDisagree, words),
        CheckReason.ReadAgain => ScanBar.Describe(ScanFlag.ReadAgain, words),
        CheckReason.MarkUnfit => words.Say("import.checkFlag.yourMarkOnThisBar"),
        CheckReason.CorrectionUnfit => words.Say("import.checkFlag.yourCorrectionOnTheEarlier"),
        CheckReason.ReferenceLeft => words.Say("import.checkFlag.seamOfTheReferenceFromHere"),
        CheckReason.ReferenceBack => words.Say("import.checkFlag.seamOfTheReferenceFromHereThe"),
        CheckReason.ReferenceJump => words.Say("import.checkFlag.jumpInTheNotesThe"),
        _ => throw new ArgumentOutOfRangeException(nameof(reason), reason, "Unknown check reason."),
    };

    /// <summary>The reason in a few words, for the flag on the score and the Check drawer: "Bar too long", «Руки угаданы».</summary>
    public static string NameOf(CheckReason reason, Words words)
    {
        return reason switch
        {
            CheckReason.BarTooLong => words.Say("import.checkFlag.barTooLong"),
            CheckReason.BarTooShort => words.Say("import.checkFlag.barTooShort"),
            CheckReason.StavesDiffer => words.Say("import.checkFlag.handsDifferInLength"),
            CheckReason.OutOfPianoRange => words.Say("import.checkFlag.noteBeyondThePiano"),
            CheckReason.GraceNotes => words.Say("import.checkFlag.graceNotes"),
            CheckReason.PageQuality => words.Say("import.checkFlag.poorPage"),
            CheckReason.EnginesDisagree => words.Say("import.checkFlag.enginesDisagree"),
            CheckReason.ReadAgain => words.Say("import.checkFlag.readByAnotherEngine"),
            CheckReason.CorrectionUnfit => words.Say("import.checkFlag.yourCorrectionDidNotFit"),
            CheckReason.MarkUnfit => words.Say("import.checkFlag.yourMarkNotUsed"),
            CheckReason.PartSeam => words.Say("import.checkFlag.partsJoinedHere"),
            CheckReason.TempoUncertain => words.Say("import.checkFlag.tempoFitsPoorly"),
            CheckReason.DenseCluster => words.Say("import.checkFlag.crowdedNotes"),
            CheckReason.HandsGuessed => words.Say("import.checkFlag.handsGuessed"),
            CheckReason.RecordingOctave => words.Say("import.checkFlag.recordingOtherOctave"),
            CheckReason.RecordingBarLength => words.Say("import.checkFlag.recordingOtherBarLength"),
            CheckReason.ReferenceLeft or CheckReason.ReferenceBack => words.Say("import.checkFlag.seamOfTheReference"),
            CheckReason.ReferenceJump => words.Say("import.checkFlag.jumpInTheNotes"),
            _ => throw new ArgumentOutOfRangeException(nameof(reason), reason, "Unknown Check reason."),
        };
    }

    /// <summary>What the reason means for the bar, in plain words for the player: what probably went wrong and what to look at.</summary>
    public static string Explain(CheckReason reason, Words words)
    {
        return reason switch
        {
            CheckReason.BarTooLong => ScanBar.Describe(ScanFlag.BarTooLong, words),
            CheckReason.BarTooShort => ScanBar.Describe(ScanFlag.BarTooShort, words),
            CheckReason.StavesDiffer => ScanBar.Describe(ScanFlag.StavesDiffer, words),
            CheckReason.OutOfPianoRange => ScanBar.Describe(ScanFlag.OutOfPianoRange, words),
            CheckReason.GraceNotes => ScanBar.Describe(ScanFlag.GraceNotes, words),
            CheckReason.PageQuality => ScanBar.Describe(ScanFlag.PageQuality, words),
            CheckReason.PartSeam => words.Say("import.checkFlag.twoPartsOfTheRecordingWere"),
            CheckReason.TempoUncertain => words.Say("import.checkFlag.mostNotesStartBetweenThe"),
            CheckReason.DenseCluster => words.Say("import.checkFlag.manyNotesStartCloseTogether"),
            CheckReason.HandsGuessed => words.Say("import.checkFlag.whichHandPlaysTheseNotes"),
            CheckReason.RecordingOctave => words.Say("import.checkFlag.inTheRecordingThisHand"),
            CheckReason.RecordingBarLength => words.Say("import.checkFlag.theScanReadsThisBar"),
            CheckReason.EnginesDisagree => ScanBar.Describe(ScanFlag.EnginesDisagree, words),
            CheckReason.ReadAgain => ScanBar.Describe(ScanFlag.ReadAgain, words),
            CheckReason.CorrectionUnfit => Describe(CheckReason.CorrectionUnfit, words),
            CheckReason.MarkUnfit => Describe(CheckReason.MarkUnfit, words),
            CheckReason.ReferenceLeft or CheckReason.ReferenceBack => words.Say("import.checkFlag.theBarsHereAreWhere"),
            CheckReason.ReferenceJump => words.Say("import.checkFlag.thePerformerRepeatsOrSkips"),
            _ => throw new ArgumentOutOfRangeException(nameof(reason), reason, "Unknown Check reason."),
        };
    }

    private static CheckReason Of(ScanFlag flag) => flag switch
    {
        ScanFlag.BarTooLong => CheckReason.BarTooLong,
        ScanFlag.BarTooShort => CheckReason.BarTooShort,
        ScanFlag.StavesDiffer => CheckReason.StavesDiffer,
        ScanFlag.OutOfPianoRange => CheckReason.OutOfPianoRange,
        ScanFlag.GraceNotes => CheckReason.GraceNotes,
        ScanFlag.PageQuality => CheckReason.PageQuality,
        ScanFlag.EnginesDisagree => CheckReason.EnginesDisagree,
        ScanFlag.ReadAgain => CheckReason.ReadAgain,
        _ => throw new ArgumentOutOfRangeException(nameof(flag), flag, "Unknown scan flag."),
    };
}