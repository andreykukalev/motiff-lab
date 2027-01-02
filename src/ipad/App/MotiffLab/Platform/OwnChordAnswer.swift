import Foundation

/// A chord as music-core takes and tells it: its root by the letter (0 for C to 6 for B) with its sign (−1 to 1), and its kind («minor»).
struct ChordChoice: Decodable, Hashable, Sendable {
    var step: Int
    var alter: Int
    var type: String
}

/// `ownReading.chord` (brief 4.7.17; canvas B-18, O-05; music-core's `OwnChordSheet`): what the sheet of one chord shows.
struct OwnChordAnswer: Decodable, Equatable, Sendable {
    struct Note: Decodable, Equatable, Sendable {
        let pitchClass: Int
        let name: String
    }

    /// A kind of chord to choose.
    struct Kind: Decodable, Equatable, Sendable {
        let type: String
        let title: String
        /// What the chord's symbol has after its root.
        let suffix: String
    }

    /// The musician's chord on the place.
    struct Own: Decodable, Equatable, Sendable {
        let onset: Double
        let end: Double
        let step: Int
        let alter: Int
        let type: String
        let symbol: String

        var chord: ChordChoice { ChordChoice(step: step, alter: alter, type: type) }
    }

    /// Another place with exactly these notes.
    struct Same: Decodable, Equatable, Sendable {
        let onset: Double
        let end: Double
        let address: String
        let addressSpoken: String
        /// The chord the app names there; nil when it names none.
        let app: String?
        /// The musician's there.
        let own: String?

        var ticks: Range<Double> { onset..<max(end, onset) }
    }

    let notes: [Note]
    /// What sounds, by MIDI numbers, from the lowest up.
    let sounding: [Int]
    /// The chord the app names there; nil when it names none.
    let app: String?
    /// What the app says of the chord: the one it reads, or why it gave it no name.
    let why: String
    /// The chord the sheet opens with.
    let first: ChordChoice
    let types: [Kind]
    let own: Own?
    let same: [Same]
}

/// `structure.key` (canvas B-03, «Тональность»; music-core's `PlaceKeyAnswer`): the keys a place is in.
struct PlaceKeyAnswer: Decodable, Equatable, Sendable {
    struct Key: Decodable, Equatable, Sendable {
        let onset: Double
        let address: String
        let addressSpoken: String
        let fifths: Int
        let mode: String
        let state: StructureAnswer.Key.State
        /// «Ля минор. Дом здесь нота A.»
        let text: String
    }

    let keys: [Key]
}

/// What «Гармония и строение» and the sheet of a chord ask of music-core about an open piece, in the key shown, `semitones` from the written notes.
/// They only read.
struct HarmonyCalls: Sendable {
    let core: PieceCore

    func keys(of place: Range<Double>, semitones: Int, isolation: isolated (any Actor)? = #isolation) async -> PlaceKeyAnswer? {
        await call(.structureKey, place, semitones)
    }

    func chord(at place: Range<Double>, semitones: Int, isolation: isolated (any Actor)? = #isolation) async -> OwnChordAnswer? {
        await call(.ownReadingChord, place, semitones)
    }

    private func call<Value: Decodable & Sendable>(_ name: PieceCore.Call, _ place: Range<Double>, _ semitones: Int,
                                                   isolation: isolated (any Actor)? = #isolation) async -> Value? {
        let core = core
        let request = facadeRequest(KeyChoice.fields(["place": Self.fields(place)], moved: semitones))
        return await MusicCore.run { FacadeAnswer.decode(Value.self, core.send(name, request), of: name.rawValue) }
    }

    static func fields(_ place: Range<Double>) -> [String: Int] { ["onset": Int(place.lowerBound), "end": Int(place.upperBound)] }
}
