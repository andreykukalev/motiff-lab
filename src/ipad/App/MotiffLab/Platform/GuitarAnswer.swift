import Foundation

/// `guitar.view` (ADR 0038, facade contract 17), what the guitar view reads of it: the MEI to engrave, the capo used and
/// whether music-core chose it, the chords in time order (the shape over the staff, the chord it sounds, whether the
/// engine is unsure), the shapes for the legend, each once, and the facts in the piece's language. The notes' strings and
/// frets are in the MEI; what sounds is `playback`'s (`GuitarPlay`).
struct GuitarViewAnswer: Decodable, Sendable {
    struct Capo: Decodable, Equatable, Sendable {
        let fret: Int
        let auto: Bool
    }

    struct Chord: Decodable, Equatable, Sendable {
        /// As it sounds.
        let symbol: String
        /// As the hand holds it under the capo: the name over the staff and in the legend.
        let shape: String
        let uncertain: Bool
    }

    struct Shape: Decodable, Equatable, Sendable {
        let name: String
        /// String 6 to string 1, nil not played.
        let frets: [Int?]
    }

    struct Fact: Decodable, Equatable, Sendable {
        let id: String
        let text: String
    }

    let mei: String
    let capo: Capo
    let chords: [Chord]
    let shapes: [Shape]
    let facts: [Fact]

    /// The fact `guitar.capo` says (why this capo, or none), in the piece's language; nil when music-core said none.
    var capoFact: String? { facts.first { $0.id == "guitar.capo" }?.text }

    /// The chord a shape sounds under the capo, by the first chord held in it; nil without a capo or where it is the same.
    func sounds(_ shape: Shape) -> String? {
        guard capo.fret > 0, let chord = chords.first(where: { $0.shape == shape.name }), chord.symbol != shape.name else { return nil }
        return chord.symbol
    }

    /// Whether the first page says something before the music: the chord shapes, or a capo the frets count from.
    var hasLegend: Bool { !shapes.isEmpty || capo.fret > 0 }

    /// The indices, in time order, of the chords the engine is unsure of.
    var uncertain: [Int] { chords.indices.filter { chords[$0].uncertain } }
}
