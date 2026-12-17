import Foundation

/// What every `recording.*` call answers (v2.0, decision record 0042, project file 24; `RecordingRequest`): the whole
/// state of one recording of the piece, named by its original's id: its saved segments and marks in time order, how it
/// sounds and the limits of the sound's settings, all music-core's (`RecordingWork`, `RecordingSound`). Times are whole
/// milliseconds of the recording. The app shows it and sends changes back by `PieceCore`'s recording calls; it works out
/// no limit and no order itself.
struct RecordingWorkAnswer: Decodable, Equatable, Sendable {
    /// A saved segment, or with no `endMs` a mark at a point.
    struct Segment: Decodable, Equatable, Identifiable, Sendable {
        let id: String
        /// The musician's name for it; nil for none.
        let name: String?
        let startMs: Int
        /// Nil for a mark at a point.
        let endMs: Int?
        /// When it was made, as music-core wrote it: sent back as it is to put a removed one back.
        let createdAt: String

        var isMark: Bool { endMs == nil }
    }

    /// How the recording sounds: the speed in percent without a change of pitch, the pause between laps of a segment, the
    /// pitch moved by semitones and cents.
    struct Sound: Decodable, Equatable, Sendable {
        let speedPercent: Int
        let pauseMs: Int
        let semitones: Int
        let cents: Int
        /// Whether every setting is the recording's own («Вернуть как в записи» has nothing to do).
        let asRecorded: Bool
    }

    /// The limits of the sound's settings: the pause from 0, the semitones and cents the same either way.
    struct Limits: Decodable, Equatable, Sendable {
        let minSpeedPercent: Int
        let maxSpeedPercent: Int
        let maxPauseMs: Int
        let maxSemitones: Int
        let maxCents: Int
    }

    /// The recording's id among the piece's originals.
    let original: String
    /// The recording's length; nil when it is not known, and then music-core holds no segment to it.
    let durationMs: Int?
    let segments: [Segment]
    let sound: Sound
    let limits: Limits
    /// Only in the answer of a removal: the segment or mark removed, which `restoreRecordingSegment` puts back.
    let removed: Segment?
}
