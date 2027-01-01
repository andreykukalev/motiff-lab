using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Import.MusicXml;

/// <summary>Stable codes for MusicXML import issues, and their descriptions in English and Russian.</summary>
internal static class MusicXmlIssueCodes
{
    // Rounded
    public const string NotesRounded = "musicxml.notes-rounded";
    public const string MetaRounded = "musicxml.meta-rounded";

    // Assumed
    public const string TempoDefault = "musicxml.tempo-default";
    public const string MeterDefault = "musicxml.meter-default";
    public const string DivisionsDefault = "musicxml.divisions-default";
    public const string VelocityDefault = "musicxml.velocity-default";
    public const string MicrotoneRounded = "musicxml.microtone-rounded";
    public const string MeasureShort = "musicxml.measure-short";
    public const string MeasureLong = "musicxml.measure-long";

    // Repaired
    public const string ZeroLengthWidened = "musicxml.zero-length-widened";
    public const string BackupBeforeMeasure = "musicxml.backup-before-measure";
    public const string PartNotListed = "musicxml.part-not-listed";
    public const string DivisionsInvalid = "musicxml.divisions-invalid";
    public const string NoteWithoutDuration = "musicxml.note-without-duration";
    public const string TieWithoutStart = "musicxml.tie-without-start";
    public const string EndingUnmatched = "musicxml.ending-unmatched";

    // Dropped
    public const string GraceNotesFlagged = "musicxml.grace-notes-flagged";
    public const string CueNotesIgnored = "musicxml.cue-notes-ignored";
    public const string UnpitchedIgnored = "musicxml.unpitched-ignored";
    public const string PitchInvalid = "musicxml.pitch-invalid";
    public const string MetaInvalid = "musicxml.meta-invalid";
    public const string MetaUnsupported = "musicxml.meta-unsupported";
    public const string TempoSuperseded = "musicxml.tempo-superseded";
    public const string MeterSuperseded = "musicxml.meter-superseded";
    public const string MeterInPickup = "musicxml.meter-in-pickup";
    public const string SlurUnmatched = "musicxml.slur-unmatched";

    /// <summary>The issue in the language (0018, preparation item 13).</summary>
    public static string Describe(string code, int count, Words words) => code switch
    {
        NotesRounded => words.Say("import.musicXmlIssueCodes.notesHadTimingRoundedTo", ("count", count)),
        MetaRounded => words.Say("import.musicXmlIssueCodes.tempoTimeOrKeySignature", ("count", count)),
        TempoDefault => words.Say("import.musicXmlIssueCodes.theScoreSetsNoTempo"),
        MeterDefault => words.Say("import.musicXmlIssueCodes.theScoreHasNoTime"),
        DivisionsDefault => words.Say("import.musicXmlIssueCodes.thePartGivesDurationsBefore"),
        VelocityDefault => words.Say("import.musicXmlIssueCodes.notesHaveNoPlaybackDynamics", ("count", count), ("defaultVelocity", MusicXmlImport.DefaultVelocity)),
        MicrotoneRounded => words.Say("import.musicXmlIssueCodes.notesWithMicrotonalAlterationsWere", ("count", count)),
        MeasureShort => words.Say("import.musicXmlIssueCodes.measuresAreShorterThanThe", ("count", count)),
        MeasureLong => words.Say("import.musicXmlIssueCodes.measuresAreLongerThanThe", ("count", count)),
        ZeroLengthWidened => words.Say("import.musicXmlIssueCodes.notesHadADurationOf", ("count", count)),
        BackupBeforeMeasure => words.Say("import.musicXmlIssueCodes.backupsGoBackPastThe", ("count", count)),
        PartNotListed => words.Say("import.musicXmlIssueCodes.thePartIsMissingFrom"),
        DivisionsInvalid => words.Say("import.musicXmlIssueCodes.divisionsValuesWereNotA", ("count", count)),
        TieWithoutStart => words.Say("import.musicXmlIssueCodes.notesEndATieThat", ("count", count)),
        NoteWithoutDuration => words.Say("import.musicXmlIssueCodes.notesRestsBackupsOrForwards", ("count", count)),
        GraceNotesFlagged => words.Say("import.musicXmlIssueCodes.graceNotesAreListedAs", ("count", count)),
        CueNotesIgnored => words.Say("import.musicXmlIssueCodes.cueNotesWereLeftOut", ("count", count)),
        UnpitchedIgnored => words.Say("import.musicXmlIssueCodes.unpitchedPercussionNotesWereLeft", ("count", count)),
        PitchInvalid => words.Say("import.musicXmlIssueCodes.notesHadAMissingOr", ("count", count)),
        MetaInvalid => words.Say("import.musicXmlIssueCodes.tempoTimeOrKeySignatures", ("count", count)),
        MetaUnsupported => words.Say("import.musicXmlIssueCodes.timeOrKeySignaturesOf", ("count", count)),
        TempoSuperseded => words.Say("import.musicXmlIssueCodes.tempoMarksWereReplacedBy", ("count", count)),
        MeterSuperseded => words.Say("import.musicXmlIssueCodes.timeSignaturesWereReplacedBy", ("count", count)),
        MeterInPickup => words.Say("import.musicXmlIssueCodes.timeSignaturesInsideThePickup", ("count", count)),
        SlurUnmatched or EndingUnmatched => Unmatched(code, count, words),
        _ => throw new ArgumentOutOfRangeException(nameof(code), code, "Unknown MusicXML issue code."),
    };

    /// <summary>Marks over several notes or bars whose start or end the file does not give.</summary>
    private static string Unmatched(string code, int count, Words words) => code == SlurUnmatched
        ? words.Say("import.musicXmlIssueCodes.slurMarksHaveNoMatching", ("count", count))
        : words.Say("import.musicXmlIssueCodes.endingBracketsHaveNoMatching", ("count", count));
}