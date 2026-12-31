import Foundation

// The draft's sheet as music-core tells it (`Projects/Drafts/TryLane`, `Facade/DraftNotationRequest`): the rows, what is
// written and the tries under it, and their notes.

/// `drafts.lanes`: a place of the draft as the rows of its sheet. A row's ticks are its own, from 0.
struct DraftLanesAnswer: Decodable, Equatable, Sendable {
    /// A bar of a row. To the page it is written with the fields the page reads (`draft-rows.ts`).
    struct Bar: Codable, Equatable, Sendable {
        let number: Int
        let onset: Int
        let end: Int
        /// The meter: beats and their unit.
        let meter: [Int]
        /// Where the bar stands in the ticks of what is written; nil in a row at a pace of its own.
        let at: Int?
        let atEnd: Int?

        private enum CodingKeys: String, CodingKey { case number, onset, end, meter, at, atEnd }

        func encode(to encoder: any Encoder) throws {
            var fields = encoder.container(keyedBy: CodingKeys.self)
            try fields.encode(number, forKey: .number)
            try fields.encode(onset, forKey: .onset)
            try fields.encode(end, forKey: .end)
        }
    }

    /// Whole bars of a row where a hand ("right", "left") plays something other than what is written.
    struct Difference: Codable, Equatable, Sendable {
        let hand: String
        let onset: Int
        let end: Int
    }

    struct Span: Decodable, Equatable, Sendable {
        let onset: Int
        let end: Int
    }

    struct Written: Decodable, Equatable, Sendable {
        /// The id `drafts.open` takes.
        let variant: String
        /// "4 × 3/8".
        let size: String
        let end: Int
        let bars: [Bar]
        /// Where it is in the piece's notes now; nil when they no longer hold it.
        let inPiece: Span?
    }

    struct Change: Decodable, Equatable, Sendable {
        let octave: Int?
    }

    /// The accompaniment a try is built as.
    struct Accompaniment: Decodable, Equatable, Sendable {
        /// What a bar of it stands on.
        struct Chord: Decodable, Equatable, Sendable {
            /// "chord", "silent", or "unnamed": the app is not sure of the bar's chord, so the bar is silent.
            let state: String
            let symbol: String
            /// The root, 0 (C) to 6 (B), and its sign; nil without a chord.
            let step: Int?
            let alter: Int?
            let quality: String?
        }

        let style: String
        /// One a bar.
        let chords: [Chord]
    }

    /// The recording beside: its stretch, or the notes recognised in it.
    struct Recording: Decodable, Equatable, Sendable {
        struct Stretch: Decodable, Equatable, Sendable {
            let from: Int
            let to: Int
        }

        /// Its row while its notes are shown, laid out as a try's.
        struct Row: Decodable, Equatable, Sendable {
            let variant: String
            let size: String
            let end: Int
            let bars: [Bar]
        }

        /// The recording among the piece's originals.
        let original: String
        /// The stretch in ms: the musician's, or the one its recognised notes are found in; nil while neither is known.
        let ms: Stretch?
        /// The notes of this place are recognised in it, so they can be shown.
        let heard: Bool
        let row: Row?
    }

    struct Try: Decodable, Equatable, Sendable {
        /// The id `drafts.open` takes: a variant's, "result" for what an older draft's steps made, or the written row's own
        /// for «Проба 1» not changed yet.
        let variant: String
        let number: Int
        /// The musician's own name for it.
        let name: String?
        /// An accompaniment's pattern by name, «Буги-вуги»; nil for any other.
        let title: String?
        /// It was put on the assistant's offer.
        let assistant: Bool
        let accompaniment: Accompaniment?
        /// What differs, in music-core's words; empty while nothing does.
        let changes: String
        /// What `drafts.try` was asked for, of which the app reads the octave alone: with twelve semitones back it leaves `changes` empty.
        let change: Change?
        /// A change is made in it; one of any other row makes a new try from that row.
        let changeable: Bool
        /// `drafts.removeTry` takes it away: not what is written, nor «Проба 1» not changed yet.
        let removable: Bool
        let size: String
        let end: Int
        let bars: [Bar]
        let fits: Bool
        /// Why it cannot stand in the piece, in words.
        let reason: String?
        /// It has the written row's bars, so the two can be heard bar by bar in turn.
        let sameBars: Bool
        /// It stands there now.
        let stands: Bool
        let differences: [Difference]
    }

    let draft: String
    let place: String
    let written: Written
    /// nil with none beside.
    let recording: Recording?
    let tries: [Try]
    /// Nothing to compare yet: one try, as written, shown as ordinary notes.
    let plain: Bool
}

/// `drafts.notation`: the notes of the rows. The first document holds what is written with every row lined up under it;
/// a row at a pace of its own has one to itself.
struct DraftNotationAnswer: Decodable, Equatable, Sendable {
    struct Row: Decodable, Equatable, Sendable {
        let variant: String
        let document: Int
        /// What the ids of its notes begin with.
        let ids: String
        let staves: Int
        /// The id of what draws each bar's right line.
        let lines: [String]
        let onsets: [DraftOnset]
    }

    /// MEI, for the engraver.
    let documents: [String]
    let rows: [Row]
}

/// A variant's own music opened to be heard (`drafts.open` with "variant", c-4b): the number it is open under, read-only;
/// the rest is `open`'s summary, which the app does not read here.
struct DraftVariantAnswer: Decodable, Sendable {
    let piece: Int32
    let variant: String
    /// With "inTurn": whose turn is when; nil for the variant alone.
    let turns: [DraftTurn]?
}

/// A stretch of what sounds that one row of the draft's sheet is heard in: its own ticks, and where they begin in the sound (`draft-rows.ts`, Turn).
struct DraftTurn: Codable, Equatable, Sendable {
    let variant: String
    let onset: Int
    let end: Int
    let at: Int
}

/// A tick of a row and the id of a note that begins there, written as a pair: [480, "r0_n_0001"].
struct DraftOnset: Codable, Equatable, Sendable {
    let tick: Int
    let note: String

    init(tick: Int, note: String) {
        (self.tick, self.note) = (tick, note)
    }

    init(from decoder: any Decoder) throws {
        var pair = try decoder.unkeyedContainer()
        tick = try pair.decode(Int.self)
        note = try pair.decode(String.self)
    }

    func encode(to encoder: any Encoder) throws {
        var pair = encoder.unkeyedContainer()
        try pair.encode(tick)
        try pair.encode(note)
    }
}
