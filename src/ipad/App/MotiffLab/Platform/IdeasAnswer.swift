import Foundation

// The ideas' typed answer (v1.6 i-18), beside PieceAnswers.swift and by its rules: a field that is not optional is one
// music-core always writes.

/// The ideas kept with the project (`Answer.Ideas`): `ideas`, and `idea.keep`, which answers them with the one it kept:
/// each idea's id, its name and the passage it was kept on ("phrase").
struct IdeasAnswer: Decodable, Sendable {
    struct Idea: Decodable, Sendable {
        let id: String
        let name: String
        let phrase: Place
    }

    /// A passage as `Answer.Place` writes it: its span in ticks and its first and last bar.
    struct Place: Decodable, Sendable {
        struct Span: Decodable, Sendable {
            let onset: Double
            let end: Double
        }

        struct Bars: Decodable, Sendable {
            let first: Int
            let last: Int
        }

        let span: Span
        let bars: Bars
    }

    let ideas: [Idea]
}
