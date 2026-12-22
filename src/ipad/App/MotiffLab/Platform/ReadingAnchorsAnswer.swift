import Foundation

/// `reading.anchors` (facade contract 18, 2.0 stage 3): the reference notes of a passage, each with its name as the
/// staff writes it and why it is one ("first", "leap", "ledger"). Inferred: the app's choice of notes, never the notes'.
struct ReadingAnchorsAnswer: Decodable, Equatable, Sendable {
    struct Anchor: Decodable, Equatable, Sendable {
        let noteId: String
        let name: String
        let hand: String
        let reasons: [String]
    }

    let anchors: [Anchor]
    let handsInferred: Bool
}
