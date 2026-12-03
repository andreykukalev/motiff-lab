import Foundation

/// `guitar.view` (ADR 0038, facade contract 17), what the guitar view reads of it: the MEI to engrave, the capo used and
/// whether music-core chose it, the chords in time order (the shape over the staff, the chord it sounds, whether the
/// engine is unsure), the shapes for the legend, each once, the facts in the piece's language, and for «Гриф» (и-2) the
/// instrument and each note's place on it. What sounds is `playback`'s (`GuitarPlay`).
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
        /// The fret its diagram starts at, as music-core gives it: 1, the nut, or the lowest fret a finger holds.
        var baseFret = 1
    }

    /// What the engine did to make the version, in the piece's language (inferred: the engine's, never the notes'), with the
    /// places it names: notes moved by an octave, the highest fret (и-3, Insights «Гитара»).
    struct Fact: Decodable, Equatable, Sendable {
        /// A place a fact names: its label, its span in ticks and the piece's notes there.
        struct Place: Decodable, Equatable, Sendable {
            let label: String
            let onset: Double
            let end: Double
            let noteIds: [String]
        }

        let id: String
        let text: String
        var places: [Place] = []
    }

    /// Where a note is played: a string, from 1 (the highest) down, and a fret counted from the capo, 0 the open string.
    struct Position: Decodable, Equatable, Hashable, Sendable {
        let string: Int
        let fret: Int
    }

    /// A note as the guitar version plays it: its id in the piece, its line ("melody" or "bass"), its time in ticks, its
    /// place on the fretboard and the other places it could take there.
    struct Note: Decodable, Equatable, Sendable {
        let id: String
        let voice: String
        let pitch: Int
        let onset: Double
        let end: Double
        let string: Int
        let fret: Int
        let alternatives: [Position]

        var position: Position { Position(string: string, fret: fret) }
    }

    /// The open strings' MIDI numbers, the 1st string (the highest) first, and the highest fret from the nut.
    struct Instrument: Decodable, Equatable, Sendable {
        let tuning: [Int]
        let frets: Int

        /// A six-string guitar in standard tuning with 20 frets (`GuitarInstrument.Standard`).
        static let standard = Instrument(tuning: [64, 59, 55, 50, 45, 40], frets: 20)
    }

    /// Where a note is played: a string, from 1 (the highest) down, and a fret counted from the capo, 0 the open string.
    struct Position: Decodable, Equatable, Hashable, Sendable {
        let string: Int
        let fret: Int
    }

    /// A note as the guitar version plays it: its id in the piece, its line ("melody" or "bass"), its time in ticks, its
    /// place on the fretboard and the other places it could take there.
    struct Note: Decodable, Equatable, Sendable {
        let id: String
        let voice: String
        let pitch: Int
        let onset: Double
        let end: Double
        let string: Int
        let fret: Int
        let alternatives: [Position]

        var position: Position { Position(string: string, fret: fret) }
    }

    /// The open strings' MIDI numbers, the 1st string (the highest) first, and the highest fret from the nut.
    struct Instrument: Decodable, Equatable, Sendable {
        let tuning: [Int]
        let frets: Int

        /// A six-string guitar in standard tuning with 20 frets (`GuitarInstrument.Standard`).
        static let standard = Instrument(tuning: [64, 59, 55, 50, 45, 40], frets: 20)
    }

    let mei: String
    let capo: Capo
    let chords: [Chord]
    let shapes: [Shape]
    let facts: [Fact]
    /// The notes in time order, each with its place (music-core writes them; a value made here may leave them out).
    var notes: [Note] = []
    var instrument = Instrument.standard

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
