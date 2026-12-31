import Foundation

/// `recording.bars` (piece 0; brief 4.12): the bars of a stretch of a recording as the scan server heard it, each with its chord, the note
/// its melody rests on and its bass. All of it is a guess, and what is unclear is nil.
struct RecordingBarsAnswer: Decodable, Equatable, Sendable {
    /// The metre the bars are of; `inferred` unless the musician named it.
    struct Signature: Decodable, Equatable, Sendable {
        let text: String
        let inferred: Bool
    }

    struct Key: Decodable, Equatable, Sendable {
        let fifths: Int
        let mode: String
        let name: String
        let inferred: Bool
    }

    struct Bar: Decodable, Equatable, Identifiable, Sendable {
        /// From the stretch's first bar; nil for its upbeat, and where no beat was found.
        let number: Int?
        /// In milliseconds of the recording.
        let startMs: Int
        let endMs: Int
        let chord: String?
        let melody: String?
        let bass: String?

        var id: Int { startMs }
        var stretch: Range<Int> { startMs..<max(endMs, startMs + 1) }
    }

    /// Nil where no beat was found.
    let signature: Signature?
    /// Nil without notes.
    let key: Key?
    let bars: [Bar]
}
