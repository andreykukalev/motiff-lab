import Foundation

/// The harmony scheme of each stretch of the form (v1.19 «Схема гармонии», plan items 2 to 5; the `dna` answer's
/// `harmonyMap`, written by music-core's `HarmonyMap`): the chords as nodes in three zones, the steps between neighbours in
/// time with how often each is heard, the moves named over them with the voicings a hand plays, the bars in order, and, where
/// no chord is returned to, the descent. Every word, chord, zone, count and voicing is music-core's; this file reads them,
/// never a musical rule of its own; the screen's rules over them are `HarmonyScheme`'s (HarmonyScheme.swift).
struct HarmonyMap: Decodable, Equatable, Sendable {
    /// "ready", "partial" or "notYet".
    let status: String
    let stretches: [Stretch]

    struct Stretch: Decodable, Equatable, Sendable, Identifiable {
        let id: String
        /// The form section's id (nil for a piece music-core finds no form in: one stretch over it all), and its letter,
        /// «A» or «A · 2» for a part of a section split at its full closes home, empty without a form.
        let section: String?
        let label: String
        /// The stretch whose scheme this one shows, having the same material; nil for its own.
        let sameAs: String?
        let passage: DnaMap.Passage
        /// One sentence on how the stretch moves.
        let lead: String
        /// "web", "descent" or "unclear" (more than half its bars unsure: no scheme, though its clear chords stay in `chords`
        /// for «По порядку» to name; a stretch with the same material never shows one read unsure, E-hmap-6).
        let kind: String
        /// Its local key in words, «ля минор».
        let key: String
        let chords: [Chord]
        let steps: [Step]
        let moves: [Move]
        let order: [Bar]
        /// One bead per chord struck, for a descent only; empty otherwise. A stretch with the same material as another has
        /// its own beads, struck where it is heard (`HarmonyScheme.matched`).
        let descent: [Bead]?

        var beads: [Bead] { descent ?? [] }
        var unclear: Bool { kind == "unclear" }
        var isDescent: Bool { kind == "descent" }
        var bars: Int { max(1, passage.lastBar - passage.firstBar + 1) }
        var range: Range<Double> { passage.onset..<passage.end }

        func chord(_ id: String?) -> Chord? { chords.first { $0.id == id } }
        func move(_ id: String?) -> Move? { moves.first { $0.id == id } }
    }

    struct Chord: Decodable, Equatable, Sendable, Identifiable {
        let id: String
        let symbol: String
        /// The forms held in one node (C, C/E, Cmaj7), as music-core spells them.
        let variants: [String]
        /// One voicing per form, MIDI, from its bass: the forms one by one on the keys.
        let voicings: [[Int]]
        /// «ля минор».
        let name: String
        let degree: String
        /// "tonic", "subdominant", "dominant" or "none".
        let function: String
        /// "home", "aside" or "tension".
        let zone: String
        /// A secondary dominant: the chord it pulls to, «G»; nil otherwise.
        let pull: String?
        /// The bars it holds: its node's weight.
        let bars: Int
        /// Where it is first heard.
        let first: DnaMap.Passage
        /// Its notes, MIDI, close and near C4.
        let voicing: [Int]
        /// The chord as the app's one chord card takes it (`ChordGlance`).
        let card: Card

        /// Its root (the letter "step" 0–6 from C, "alter"), its id as reference.chord takes it ("minor", "dominant7") and
        /// its step and function in its key in words, «i · тоника» (nil without a step): music-core's.
        struct Card: Decodable, Equatable, Sendable {
            let step: Int
            let alter: Int
            let type: String
            let role: String?

            var request: ChordCardRequest { ChordCardRequest(step: step, alter: alter, type: type, role: role) }
        }
    }

    /// Two neighbours in time, each pair once, and how often the music goes so.
    struct Step: Decodable, Equatable, Sendable {
        let from: String
        let to: String
        let count: Int
        /// The move this step belongs to; nil for none.
        let move: String?
    }

    /// A recurring path of two to four chords, named («Уйти и вернуться»), or the chords themselves where unnamed.
    struct Move: Decodable, Equatable, Sendable, Identifiable {
        let id: String
        let name: String
        /// "awayAndBack", "circleThrough", "majorAndBack", "slide", "home" or "plain".
        let kind: String
        let chords: [String]
        /// «Am → E → Am · тоника → доминанта → тоника».
        let terms: String
        /// One voicing per chord of the move, MIDI: what the hand holds.
        let hand: [[Int]]
        /// The left hand's block chords taken as written.
        let handWritten: Bool
        /// Which notes stay under the fingers and which move where.
        let handWords: String
        /// «Так 6 раз в разделе A и ещё в C.»
        let `where`: String
        /// Every place it is heard; the first is the one heard first.
        let passages: [DnaMap.Passage]
        /// The move's voicings engraved, for the card's notes.
        let mei: String
    }

    /// A bar of «По порядку».
    struct Bar: Decodable, Equatable, Sendable {
        let bar: Int
        /// Its chord's id; nil for a bar with no chord (a melody alone) or one read unsure.
        let chord: String?
        let unsure: Bool
        /// "full" or "half" where the music closes in it; nil otherwise.
        let close: String?
    }

    /// A chord struck in a descent: named only where music-core is sure.
    struct Bead: Decodable, Equatable, Sendable {
        let chord: String?
        let symbol: String?
        /// Its lowest note, MIDI: the bead's height.
        let low: Int
        /// When it is struck, in ticks.
        let at: Double
        let unsure: Bool
    }

    /// The stretch whose scheme a stretch shows: the one it has the same material as, else itself (E-scheme-5).
    func drawn(_ stretch: Stretch) -> Stretch {
        stretch.sameAs.flatMap { same in stretches.first { $0.id == same } } ?? stretch
    }
}

/// The `dna` answer's `harmonyMap`, read as a typed answer (`FacadeAnswer.decode`): nil where music-core gives none.
struct HarmonyAnswer: Decodable {
    let harmonyMap: HarmonyMap?
}
