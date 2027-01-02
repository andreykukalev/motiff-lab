import Foundation

// What music-core answers of the chosen place's rhythm (2.0 stage 3; facade contract 18, `RhythmRequest`): the count over
// its notes, its two hands as lanes, and how it is made. The app computes none of it: it hands the first to the notes'
// page, the second to the roll's, and writes the third in its panel. Fixture: `tests/contracts/facade-answers/rhythm.json`.

/// `rhythm.count` («Счёт над нотами», brief 4.4.14): a mark at each beat of the place or the piece and at each part its bar divides
/// it into, with what it says («1», «и», «·») and its kind ("beat", "half" or "part").
struct RhythmCountAnswer: Decodable, Sendable, Equatable {
    struct Mark: Decodable, Sendable, Equatable {
        let at: Double
        let text: String
        let kind: String
    }

    let marks: [Mark]
    /// The starts of the bars where the count is no longer that of the bar before.
    let changes: [Double]
    /// Nothing is counted, as the meter there is not known.
    let noMeter: Bool

    /// The count as the notes' page takes it (`count`): all the marks, or with `top` those of the page's first line and from each change.
    func argument(top: Bool) -> [String: Any] {
        ["marks": marks.map { ["at": $0.at, "text": $0.text, "kind": $0.kind] as [String: Any] }, "changes": changes, "top": top]
    }
}

/// A stretch of the piece in ticks, as the rhythm answers write one.
struct RhythmSpan: Decodable, Sendable, Equatable {
    let onset: Double
    let end: Double

    var argument: [String: Any] { ["onset": onset, "end": end] }
}

/// `rhythm.hands` («Ритм двух рук одной полосой», brief 4.4.13): the place's bars and beats, each hand's strokes, and
/// the ticks where the hands strike together; `inferred` when a hand was read by the app, not written in the notes.
struct RhythmHandsAnswer: Decodable, Sendable, Equatable {
    struct Bar: Decodable, Sendable, Equatable {
        let number: Int
        let onset: Double
        let end: Double
    }

    /// A beat and its number in its bar.
    struct Beat: Decodable, Sendable, Equatable {
        let at: Double
        let number: Int
    }

    let bars: [Bar]
    let beats: [Beat]
    let right: [RhythmSpan]
    let left: [RhythmSpan]
    let together: [Double]
    let inferred: Bool

    /// The answer as the roll's page takes it (`rhythm`'s "hands").
    var argument: [String: Any] {
        [
            "bars": bars.map { ["number": $0.number, "onset": $0.onset, "end": $0.end] as [String: Any] },
            "beats": beats.map { ["at": $0.at, "number": $0.number] as [String: Any] },
            "right": right.map(\.argument), "left": left.map(\.argument), "together": together,
        ]
    }
}

/// `rhythm.place` («Как устроен ритм этого места», brief 4.6.9): the bar rhythms the place repeats, each with its bars
/// in words, where they are, and its figure in note signs with how it is said; and the place's syncopations. Empty lists
/// when there is nothing to say; `inferred` where the notes stand off the grid of note values or were heard in a
/// recording, so the rhythm is the app's reading of them.
struct RhythmPlaceAnswer: Decodable, Sendable, Equatable {
    struct Pattern: Decodable, Sendable, Equatable {
        let bars: [Int]
        let label: String
        let places: [RhythmSpan]
        let figure: String?
        let spoken: String?
    }

    /// A syncopation: where it is as the screen writes it («после 2.1, до 2.2») and as VoiceOver says it (`spoken`,
    /// «такт 2, после доли 1, до доли 2»), both music-core's.
    struct Syncopation: Decodable, Sendable, Equatable {
        let label: String
        let spoken: String
        let onset: Double
        let end: Double
        let noteIds: [String]
    }

    let patterns: [Pattern]
    let syncopations: [Syncopation]
    let inferred: Bool

    /// Whether there is anything to say of the place's rhythm (rule 19: nothing is said of nothing).
    var isEmpty: Bool { patterns.isEmpty && syncopations.isEmpty }
}
