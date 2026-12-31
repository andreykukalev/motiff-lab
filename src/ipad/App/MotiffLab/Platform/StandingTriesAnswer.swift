import Foundation

/// `drafts.standing`: the tries of the piece's drafts that stand in the piece in the place of what is written (docs/facade-contract.md), from its start on.
struct StandingTriesAnswer: Decodable, Equatable, Sendable {
    struct Try: Decodable, Equatable, Sendable {
        let draft: String
        let place: String
        let variant: String
        let number: Int
        /// The musician's own name for it.
        let name: String?
        /// The bars it stands in, in the ticks of the piece.
        let onset: Int
        let end: Int
        /// Which notes it has: another once they are changed.
        let music: String

        var ticks: Range<Double> { Double(onset)..<Double(end) }

        /// What the piece's notes are of it: the same while only its name or its number is another.
        var notes: [String] { [draft, place, variant, String(onset), String(end), music] }
    }

    let tries: [Try]
}
