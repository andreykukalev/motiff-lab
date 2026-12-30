import Foundation

/// `reading.anchors` (facade contract 18; canvas IN-28): the notes of a passage, each with the name to write by it as «Как называть
/// ноты» says, without an octave, and whether it is a reference note. Inferred: the app's choice of reference notes, never the notes'.
struct ReadingAnchorsAnswer: Decodable, Equatable, Sendable {
    struct Note: Decodable, Equatable, Sendable {
        let id: String
        let name: String
        let anchor: Bool
    }

    let notes: [Note]
}
