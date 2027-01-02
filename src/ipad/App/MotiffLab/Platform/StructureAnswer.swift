import Foundation

/// What «Как устроена» asks of music-core about an open piece: three calls that only read. Keys and notes are named as shown, `semitones` from the written notes.
struct StructureCalls: Sendable {
    let core: PieceCore

    /// `structure`: what the notes state.
    func structure(semitones: Int, isolation: isolated (any Actor)? = #isolation) async -> StructureAnswer? {
        await call(.structure, facadeRequest(KeyChoice.fields([:], moved: semitones)))
    }

    /// `structure.count`: how much of the piece is new.
    func count(isolation: isolated (any Actor)? = #isolation) async -> StructureCount? { await call(.structureCount, nil) }

    /// `structure.guess`: the app's version of the piece's sections.
    func guess(semitones: Int, isolation: isolated (any Actor)? = #isolation) async -> SectionGuessAnswer? {
        await call(.structureGuess, facadeRequest(KeyChoice.fields([:], moved: semitones)))
    }

    private func call<Value: Decodable & Sendable>(_ name: PieceCore.Call, _ request: String?, isolation: isolated (any Actor)? = #isolation) async -> Value? {
        let core = core
        return await MusicCore.run { FacadeAnswer.decode(Value.self, core.send(name, request), of: name.rawValue) }
    }
}

/// `structure` («Как устроена», brief 4.7.1; music-core's `StructureRequest`): what the notes state, known before anything is counted.
struct StructureAnswer: Decodable, Equatable, Sendable {
    /// The key at the piece's start, or the one key a guess gives the whole piece.
    struct Key: Decodable, Equatable, Sendable {
        enum State: String, Decodable, Sendable {
            /// The notes state it, the musician named it (it wins), or the app guesses it.
            case notes, own, guess
        }

        let name: String
        /// «ля минор», guessed «Похоже, ля минор».
        let text: String
        let fifths: Int
        let mode: String
        let state: State
        /// The keys the musician may name in its place; none where the notes state one or it changes in the piece.
        let others: [NamedKey]

        var named: NamedKey { NamedKey(name: name, fifths: fifths, mode: mode) }
    }

    struct NamedKey: Decodable, Hashable, Sendable {
        let name: String
        let fifths: Int
        let mode: String
    }

    /// Where the key, the meter or the tempo changes: its bar, and what it changes to.
    struct Change: Decodable, Equatable, Sendable {
        let onset: Double
        let end: Double
        let address: String
        let text: String
        /// «Такт 55: ля минор», for VoiceOver.
        let spoken: String
    }

    struct Printed: Decodable, Equatable, Sendable {
        let key: Key?
        let meter: String?
        let tempo: String?
        let changes: [Change]
    }

    struct Stretch: Decodable, Equatable, Sendable {
        let onset: Double
        let end: Double

        var ticks: Range<Double> { onset..<max(end, onset) }
    }

    let printed: Printed
    /// The first bar of a recording whose place is still in doubt: until it is checked nothing is counted by bars.
    let unchecked: Stretch?
}

/// `structure.count` (brief 4.7.8): how much of the piece is new, and whether the app has a version of its sections.
struct StructureCount: Decodable, Equatable, Sendable {
    /// One of the musician's sections, and how much of it is new.
    struct Section: Decodable, Equatable, Sendable {
        let onset: Double
        let end: Double
        let address: String
        let addressSpoken: String
        let name: String?
        /// «новых 14 из 24», «повтор начала», and the shorter «14 из 24» where the row has no room for it.
        let text: String
        let short: String
        let spoken: String
    }

    struct Novelty: Decodable, Equatable, Sendable {
        let new: Int
        let bars: Int
        /// Every bar of the piece is in one of the two.
        let newPlaces: [StructureAnswer.Stretch]
        let repeatPlaces: [StructureAnswer.Stretch]
        let sections: [Section]
    }

    /// nil while a bar of a recording is unchecked.
    let novelty: Novelty?
    /// Whether there is a version of the sections to show (`structure.guess`).
    let guess: Bool
}

/// `structure.guess` (brief 4.7.8; music-core's `SectionGuessAnswer`): the app's version of the sections, beside the musician's own only where
/// it parts from them.
struct SectionGuessAnswer: Decodable, Equatable, Sendable {
    /// A sentence and how VoiceOver says it.
    struct Ground: Decodable, Equatable, Sendable {
        let text: String
        let spoken: String
    }

    struct Section: Decodable, Equatable, Sendable {
        let letter: String
        let onset: Double
        let end: Double
        let address: String
        let addressSpoken: String

        var ticks: Range<Double> { onset..<max(end, onset) }
    }

    struct Difference: Decodable, Equatable, Sendable {
        let letter: String
        let onset: Double
        let end: Double
        let address: String
        let addressSpoken: String
        /// Where the app's starts, «39.3».
        let at: String
        /// Where theirs starts, and «40.»; nil where they have no section there.
        let was: Double?
        let wasAt: String?
        /// Why the app starts it there.
        let text: String
        let spoken: String
    }

    let headline: String
    let grounds: [Ground]
    let sections: [Section]
    let differences: [Difference]
}

/// `ownReading` and `ownReading.edit` (decision record 0046) as the screen reads them: the sections the musician marked and the chords they said.
struct OwnReadingAnswer: Decodable, Equatable, Sendable {
    struct Section: Decodable, Equatable, Sendable {
        let onset: Double
        let end: Double
        let address: String
        let addressSpoken: String
        /// nil for a section with no name.
        let name: String?

        var ticks: Range<Double> { onset..<max(end, onset) }
    }

    struct Chord: Decodable, Equatable, Sendable {
        let onset: Double
        let end: Double
        let address: String
        let addressSpoken: String
        let symbol: String

        var ticks: Range<Double> { onset..<max(end, onset) }
    }

    let sections: [Section]
    let chords: [Chord]
}
