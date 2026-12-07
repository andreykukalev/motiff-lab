import Foundation

/// The key the piece's notes show and sound in, as the player chose it in «Тональность» (version 1.10 in «Инструмент», on
/// the bottom shelf since 1.13; spec «Другая тональность», ADR 0027 section 10): how many semitones from the written notes, −12 to 12, 0 as written.
/// Kept on this iPad for each piece (`PieceChoice`, `motiff.key.<project id>`), never in the project file or online: the
/// notes moved are a view music-core works out per call (`"semitones"` on notation, playback, roll, guitar.view and
/// drafts.newGuitar); the piece does not change.
struct KeyChoice: PieceChoice, Equatable, Sendable {
    var semitones = 0

    /// The farthest the notes move either way: an octave (music-core's `OpenPiece.MaxSemitones`).
    static let farthest = 12
    /// Kept on this device as `motiff.key.<project id>`; as written when none was.
    static let prefix = "motiff.key."

    /// The choice `by` semitones from this one, never past an octave either way (the menu's «−½» and «+½»).
    func stepped(by change: Int) -> KeyChoice {
        KeyChoice(semitones: min(max(semitones + change, -Self.farthest), Self.farthest))
    }

    /// A call's `fields` with "semitones" for notes shown `semitones` from the written ones; as they were for 0, so a
    /// request of the written notes is the same as before 1.10.
    static func fields(_ fields: [String: Any], moved semitones: Int) -> [String: Any] {
        semitones == 0 ? fields : fields.merging(["semitones": semitones]) { _, new in new }
    }

    /// The move as the button's badge says it: «+3», «−2», «+12» (a true minus sign); nil as written.
    static func badge(_ semitones: Int) -> String? {
        semitones == 0 ? nil : semitones > 0 ? "+\(semitones)" : "\u{2212}\(-semitones)"
    }
}

/// notation's "key" (facade 17, v1.10 key-core): the key the notes are shown in and the written one, each with its name in
/// the player's language (null where the score writes no key signature), the line that says how the piece is written, and
/// the circle of the twelve keys of the original's mode, each with the semitones that move the piece there the nearer way
/// (`Transposition.Semitones`), which the app sends as they are.
struct NotationKeyAnswer: Decodable, Sendable, Equatable {
    struct Key: Decodable, Sendable, Equatable {
        let fifths: Int
        let mode: String
        let name: String
        /// The original's: its mode read from the notes, or the whole key worked out by the app; nil for the key shown.
        var inferred: Bool?
    }

    /// One key of the circle: its fifths, its name and the move to it from the original.
    struct CircleKey: Decodable, Sendable, Equatable {
        let fifths: Int
        let name: String
        let semitones: Int

        /// Its place on the circle of fifths, as music-core's `KeyCircle.PositionOf` counts it: 0 at the top for C major and
        /// A minor, clockwise by fifths.
        var position: Int { Self.position(fifths: fifths) }

        /// The place on the circle of a key with `fifths`, the shown and the original keys' too.
        static func position(fifths: Int) -> Int { (fifths % 12 + 12) % 12 }
    }

    struct Answer: Decodable, Sendable, Equatable {
        let semitones: Int
        let original: Key?
        let shown: Key?
        /// «Пьеса написана в ля миноре», «Тональность определена приложением: ля минор» or «Тональность в пьесе не указана».
        let written: String
        let circle: [CircleKey]
    }

    let key: Answer
}
