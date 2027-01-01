using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Import.Midi;

/// <summary>Stable codes for MIDI import issues, and their descriptions in English and Russian.</summary>
internal static class MidiIssueCodes
{
    // Rounded
    public const string NotesRounded = "midi.notes-rounded";
    public const string MetaRounded = "midi.meta-rounded";

    // Assumed
    public const string TempoDefault = "midi.tempo-default";
    public const string MeterDefault = "midi.meter-default";
    public const string NoteOffMissing = "midi.note-off-missing";
    public const string SamePitchOverlap = "midi.same-pitch-overlap";
    public const string TempoOutsideFirstTrack = "midi.tempo-outside-first-track";
    public const string Format0WithManyTracks = "midi.format0-many-tracks";
    public const string HandsInferred = "midi.hands-inferred";

    // Repaired
    public const string ZeroLengthWidened = "midi.zero-length-widened";
    public const string TrackDamaged = "midi.track-damaged";
    public const string TrackTruncated = "midi.track-truncated";
    public const string EndOfTrackMissing = "midi.end-of-track-missing";
    public const string TrackCountMismatch = "midi.track-count-mismatch";
    public const string TrailingBytes = "midi.trailing-bytes";

    // Dropped
    public const string DrumsExcluded = "midi.drums-excluded";
    public const string NoteOffUnmatched = "midi.note-off-unmatched";
    public const string ControllersIgnored = "midi.controllers-ignored";
    public const string PitchBendIgnored = "midi.pitch-bend-ignored";
    public const string AftertouchIgnored = "midi.aftertouch-ignored";
    public const string SysExIgnored = "midi.sysex-ignored";
    public const string MetaIgnored = "midi.meta-ignored";
    public const string MetaInvalid = "midi.meta-invalid";
    public const string TempoSuperseded = "midi.tempo-superseded";
    public const string MeterSuperseded = "midi.meter-superseded";
    public const string KeySuperseded = "midi.key-superseded";
    public const string UnknownChunk = "midi.unknown-chunk";
    public const string DataAfterEndOfTrack = "midi.data-after-end-of-track";

    /// <summary>The issue in the language (0018, preparation item 13).</summary>
    public static string Describe(string code, int count, Words words) => code switch
    {
        NotesRounded => words.Say("import.musicXmlIssueCodes.notesHadTimingRoundedTo", ("count", count)),
        MetaRounded => words.Say("import.musicXmlIssueCodes.tempoTimeOrKeySignature", ("count", count)),
        TempoDefault => words.Say("import.midiIssueCodes.theFileSetsNoTempo"),
        MeterDefault => words.Say("import.midiIssueCodes.theFileHasNoTime"),
        NoteOffMissing => words.Say("import.midiIssueCodes.notesHadNoNoteOff", ("count", count)),
        SamePitchOverlap => words.Say("import.midiIssueCodes.notesStartedWhileTheSame", ("count", count)),
        TempoOutsideFirstTrack => words.Say("import.midiIssueCodes.tempoChangesFoundOutsideThe", ("count", count)),
        Format0WithManyTracks => words.Say("import.midiIssueCodes.theFileSaysItIs"),
        HandsInferred => words.Say("import.midiIssueCodes.theFileHasBothHands", ("count", count)),
        ZeroLengthWidened => words.Say("import.midiIssueCodes.notesEndedAtTheSame", ("count", count)),
        TrackDamaged => words.Say("import.midiIssueCodes.theTrackIsDamagedEvents"),
        TrackTruncated => words.Say("import.midiIssueCodes.theTrackIsShorterThan"),
        EndOfTrackMissing => words.Say("import.midiIssueCodes.theTrackHasNoEnd"),
        TrackCountMismatch => words.Say("import.midiIssueCodes.theHeadersTrackCountDoes"),
        TrailingBytes => words.Say("import.midiIssueCodes.theFileEndsWithStray"),
        DrumsExcluded => words.Say("import.midiIssueCodes.notesOnTheDrumChannel", ("count", count)),
        NoteOffUnmatched => words.Say("import.midiIssueCodes.noteOffsHadNoMatching", ("count", count)),
        ControllersIgnored => words.Say("import.midiIssueCodes.controllerMessagesWereLeftOut", ("count", count)),
        PitchBendIgnored => words.Say("import.midiIssueCodes.pitchBendMessagesWereLeft", ("count", count)),
        AftertouchIgnored => words.Say("import.midiIssueCodes.aftertouchMessagesWereLeftOut", ("count", count)),
        SysExIgnored => words.Say("import.midiIssueCodes.systemExclusiveMessagesWereLeft", ("count", count)),
        MetaIgnored => words.Say("import.midiIssueCodes.textMarkerOrOtherMeta", ("count", count)),
        MetaInvalid => words.Say("import.midiIssueCodes.tempoTimeOrKeySignature", ("count", count)),
        TempoSuperseded => words.Say("import.midiIssueCodes.tempoChangesWereReplacedBy", ("count", count)),
        MeterSuperseded => words.Say("import.midiIssueCodes.timeSignaturesWereReplacedBy", ("count", count)),
        KeySuperseded => words.Say("import.midiIssueCodes.keySignaturesWereReplacedBy", ("count", count)),
        UnknownChunk => words.Say("import.midiIssueCodes.chunksOfAnUnknownType", ("count", count)),
        DataAfterEndOfTrack => words.Say("import.midiIssueCodes.theTrackHasDataAfter"),
        _ => throw new ArgumentOutOfRangeException(nameof(code), code, "Unknown MIDI issue code."),
    };
}