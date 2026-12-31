import Foundation

// What music-core answers of the musician's own phrases and of two places side by side, typed (contract 18, decision
// record 0043): `phrases`, `phrases.edit`, `phrases.neighbour`, `places.compare`. The other answers of an open piece
// are in PieceAnswers.swift; who reads these is Selection/Phrases.swift.

/// The musician's own phrases (`OwnPhrasesAnswer`, contract 18, decision record 0043): `phrases` and `phrases.edit`. A piece
/// has none until the musician sets them: nothing finds any.
struct PhrasesAnswer: Decodable, Sendable {
    /// A phrase: its number from 1, the musician's name for it (null for none), where it lies (its ticks, its bars, the
    /// bar and beat it starts at, the span a tap selects), its parts, none while it is not divided, and the letters its
    /// parts would have with one more («Разделить здесь»: music-core's alphabet, never the app's).
    struct Phrase: Decodable, Sendable {
        let number: Int
        let name: String?
        let onset: Double
        let end: Double
        let firstBar: Int
        let lastBar: Int
        let bar: Int
        let beat: Int
        let selectable: SpanAnswer
        let parts: [Part]
        let splitLetters: [String]
    }

    /// A part of a divided phrase («3а», «3б»): its place in the phrase from 0, its letter in the player's language, its
    /// name (null for none) and where it lies.
    struct Part: Decodable, Sendable {
        let index: Int
        let letter: String
        let name: String?
        let onset: Double
        let end: Double
        let selectable: SpanAnswer
    }

    /// A section of the form (`Answer.FormSection`, A, B, A′…): its letter, where it is, the sections it shares its music
    /// with, and the span a tap selects (at most 32 bars). The app's type is `FormSection`.
    struct Section: Decodable, Sendable {
        let id: String
        let label: String
        let passage: Passage
        let selectable: SpanAnswer?
        let sharesWith: [String]?
    }

    struct Passage: Decodable, Sendable {
        let onset: Double
        let end: Double
        let firstBar: Int
        let lastBar: Int
    }

    let phrases: [Phrase]
    /// The rest of the piece after the last phrase, which is no phrase (the whole piece with no phrases); null once a
    /// phrase ends where the piece does. The music between two phrases is not told: it is what no phrase holds.
    let unmarked: Passage?
    /// What the project keeps of the phrases now, and (from `phrases.edit`) before the edit: one step of Undo.
    let state: PhraseState
    let previous: PhraseState?
    /// Where every bookmark stands after `phrases.edit`, and stood before it.
    let bookmarks: [BookmarkPlace]?
    let previousBookmarks: [BookmarkPlace]?
    let sections: [Section]
}

/// What the project keeps of the musician's phrases, as music-core answers it ("state", "previous"): where each phrase
/// starts and ends, in time order and none over another, the ticks their parts are divided at, the names by the tick each phrase or part starts at, and the tick of the
/// place an earlier version kept to go on from, which nothing shows now. Sent back as it is to undo or redo a step
/// (`PhraseStand.request`).
struct PhraseState: Codable, Equatable, Sendable {
    struct Name: Codable, Equatable, Sendable {
        var at: Int
        var name: String
    }

    var spans: [KeptSpan]
    var cuts: [Int]
    var names: [Name]
    var partNames: [Name]
    var remembered: Int?
}

/// Where a phrase or a bookmark lies, in ticks, as `phrases.edit` answers it and takes it back.
struct KeptSpan: Codable, Equatable, Sendable {
    var onset: Int
    var end: Int
}

/// Where a bookmark stands, as `phrases.edit` answers it and takes it back.
struct BookmarkPlace: Codable, Equatable, Sendable {
    var id: String
    var span: KeptSpan
}

/// One side of a step of the phrases' Undo: the phrases, and where the bookmarks stood with them, as a boundary moved takes
/// those of its phrases along (#1440).
struct PhraseStand: Equatable, Sendable {
    var state: PhraseState
    var bookmarks: [BookmarkPlace]

    private struct Restore: Encodable {
        let restore: PhraseState
        let expected: PhraseState
        let bookmarks: [BookmarkPlace]
        let expectedBookmarks: [BookmarkPlace]
    }

    /// What `phrases.edit` is asked to bring this back from `left`, the other side of the step.
    func request(from left: PhraseStand) -> String {
        let asked = Restore(restore: state, expected: left.state, bookmarks: bookmarks, expectedBookmarks: left.bookmarks)
        return (try? JSONEncoder().encode(asked)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
}

/// Where a shelf arrow goes (`phrases.neighbour`): the neighbouring phrase or part, null where there is none.
struct PhraseNeighbourAnswer: Decodable, Sendable {
    let place: SpanAnswer?
}

/// Two places of a piece compared (`places.compare`): what is the same, what differs, and both written one under the other.
struct PlacesCompareAnswer: Decodable, Equatable, Sendable {
    enum Are: String, Decodable, Sendable {
        case same, differing, littleInCommon, otherMeter
    }

    struct Span: Decodable, Equatable, Sendable {
        let onset: Double
        let end: Double

        var ticks: Range<Double> { onset..<max(end, onset) }
    }

    /// Two bars that stand one under the other, by their numbers; nil opposite nothing.
    struct Bar: Decodable, Equatable, Sendable {
        let first: Int?
        let second: Int?
        let same: Bool
    }

    /// Same bars that may be folded: the pairs `from` to `to`, by index, and where they are in each place.
    struct Fold: Decodable, Equatable, Sendable {
        let from: Int
        let to: Int
        let first: Span
        let second: Span
    }

    /// What one frame is round: the pairs `from` to `to`, by index, and what stands between the rows.
    struct Difference: Decodable, Equatable, Sendable {
        struct Side: Decodable, Equatable, Sendable {
            /// The elements of `document` that differ.
            let notes: [String]
            /// What is played of this place; nil where it has nothing there.
            let hear: Span?
        }

        let from: Int
        let to: Int
        let lines: [String]
        let spoken: String
        let first: Side
        let second: Side

        /// Both, in the places' order.
        var sides: [Side] { [first, second] }
    }

    let are: Are
    /// How much higher the second place is than it is shown; 0 as written.
    let semitones: Int
    let line: String
    let spoken: String
    let bars: [Bar]
    let folds: [Fold]
    let differences: [Difference]
    let document: String

    /// Two places of an open piece shown `semitones` from the written notes, `phrases` when both are the musician's; `written`: whatever keys they are in.
    /// Nil when music-core refuses.
    static func read(piece: Int32, _ first: Range<Double>, _ second: Range<Double>, phrases: Bool, written: Bool, semitones: Int) async -> PlacesCompareAnswer? {
        func place(_ ticks: Range<Double>) -> [String: Any] { ["onset": Int(ticks.lowerBound), "end": Int(ticks.upperBound)] }
        let request = facadeRequest(["first": place(first), "second": place(second), "phrases": phrases, "written": written, "semitones": semitones])
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.placesCompare, request) }
        return FacadeAnswer.decode(PlacesCompareAnswer.self, answer, of: "places.compare")
    }
}
