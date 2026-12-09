import Foundation

/// The harmony scheme of each stretch of the form (v1.19 «Схема гармонии», plan items 2 to 5; the `dna` answer's
/// `harmonyMap`, written by music-core's `HarmonyMap`): the chords as nodes in three zones, the steps between neighbours in
/// time with how often each is heard, the moves named over them with the voicings a hand plays, the bars in order, and, where
/// no chord is returned to, the descent. Every word, chord, zone, count and voicing is music-core's; this file reads them
/// and holds the screen's rules over them (`HarmonyScheme`), never a musical rule of its own.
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

/// What is chosen on the scheme: a move (from its step), a chord (its node, a cell of «По порядку») or a bead of a descent.
enum SchemeChoice: Equatable, Sendable {
    case move(String)
    case chord(String)
    case bead(Int)
}

/// The scheme's rules over music-core's answer (HarmonySchemeTests): which stretch shows, the form strip, what is lit while
/// the stretch plays, the keys a move's step shows. No chord, zone or count is worked out here.
enum HarmonyScheme {
    /// The stretch shown: the one chosen, else the first with a scheme, else the first; nil where music-core has none yet
    /// (E-scheme-1: no scheme block).
    static func stretch(_ map: HarmonyMap?, chosen: String?) -> HarmonyMap.Stretch? {
        guard let map, map.status != "notYet" else { return nil }
        return map.stretches.first { $0.id == chosen } ?? map.stretches.first { !$0.unclear } ?? map.stretches.first
    }

    /// What the card shows when nothing is chosen yet: the stretch's first move, else its heaviest chord (E-scheme-2).
    static func choice(_ chosen: SchemeChoice?, in stretch: HarmonyMap.Stretch) -> SchemeChoice? {
        if let chosen { return chosen }
        if let move = stretch.moves.first { return .move(move.id) }
        return stretch.chords.max { $0.bars < $1.bars }.map { .chord($0.id) }
    }

    /// A section of the form strip: its letter and bars, and its stretches (more than one where it is split).
    struct StripSection: Equatable {
        var section: FormSection
        var parts: [HarmonyMap.Stretch]
        var bars: Int { max(1, section.lastBar - section.firstBar + 1) }
        /// The share of the section's width each part takes, by the bars it holds («A · 1» of 16 bars and «A · 2» of 8:
        /// two thirds and one third).
        var shares: [Double] {
            let total = parts.reduce(0) { $0 + $1.bars }
            return parts.map { Double($0.bars) / Double(max(1, total)) }
        }
    }

    /// The form's sections in order, each with its stretches, a section music-core gives no stretch for kept with none.
    static func strip(_ form: [FormSection], _ map: HarmonyMap) -> [StripSection] {
        form.map { section in StripSection(section: section, parts: map.stretches.filter { $0.section == section.id }) }
    }

    /// A zone's colour token, the function's it stands for (`CircleDrawing.functionColour`): home the tonic's, tension the
    /// dominant's, aside the subdominant's (the lead's decision 8); its tint with `-tint`.
    static func zoneColour(_ zone: String) -> String {
        CircleDrawing.functionColour(zone == "home" ? "tonic" : zone == "tension" ? "dominant" : "subdominant")
    }

    /// The zones left to right, home first.
    static let zones = ["home", "aside", "tension"]

    /// The bar of «По порядку» sounding at a tick: the index of the bar that holds it; nil outside the stretch.
    static func sounding(_ order: [HarmonyMap.Bar], _ map: DnaMap, tick: Double) -> Int? {
        order.firstIndex { map.bar($0.bar)?.contains(tick) ?? false }
    }

    /// The step the music has just taken at a bar of «По порядку»: from the last chord before it that differs to its chord.
    static func step(into index: Int, _ order: [HarmonyMap.Bar]) -> (from: String, to: String)? {
        guard order.indices.contains(index), let to = order[index].chord,
              let from = order[..<index].last(where: { $0.chord != nil && $0.chord != to })?.chord else { return nil }
        // The same chord held on over several bars stays lit on the step that brought it (bars without a chord between).
        return (from, to)
    }

    /// What «Сыграть раздел» lights in cobalt as the stretch plays: the cell of the bar sounding, its chord's node, the step
    /// the music took into it, a descent's bead last struck.
    struct Lit: Equatable {
        var cell: Int
        var chord: String?
        /// The index of the step in the drawn stretch's `steps`.
        var step: Int?
        var bead: Int?
    }

    /// The path lit at a tick while the stretch plays; nil outside it. The bead lit is the drawn one that stands for the
    /// stretch's own bead last struck (`matched`), so a stretch showing another's descent lights it too.
    static func lit(_ stretch: HarmonyMap.Stretch, drawn: HarmonyMap.Stretch, _ map: DnaMap, tick: Double) -> Lit? {
        guard let cell = sounding(stretch.order, map, tick: tick) else { return nil }
        let into = step(into: cell, stretch.order)
        let struck = stretch.beads.lastIndex { $0.at <= tick && stretch.range.contains($0.at) }
        let bead = drawn.isDescent ? struck.flatMap { matched($0, from: stretch.beads, to: drawn.beads) } : nil
        return Lit(cell: cell, chord: stretch.order[cell].unsure ? nil : stretch.order[cell].chord,
                   step: into.flatMap { into in drawn.steps.firstIndex { $0.from == into.from && $0.to == into.to } }, bead: bead)
    }

    /// The bead of `to` that stands for bead `index` of `from`, a descent shown for a stretch with the same material
    /// (E-scheme-5): of the beads with the same chord (unsure with unsure), the one at the nearest point of the way; the same
    /// index where the two descents are one. Nil where `to` has no such chord.
    static func matched(_ index: Int, from: [HarmonyMap.Bead], to: [HarmonyMap.Bead]) -> Int? {
        guard from.indices.contains(index) else { return nil }
        let bead = from[index]
        let point = from.count > 1 ? Double(index) / Double(from.count - 1) * Double(max(0, to.count - 1)) : 0
        return to.indices.filter { to[$0].chord == bead.chord && to[$0].unsure == bead.unsure }
            .min { abs(Double($0) - point) < abs(Double($1) - point) }
    }

    /// The piece's memo with the stretch's own key where music-core names one: its `heading` is the line that takes the
    /// place of «Тональность» and «Размер и темп» (v1.19 plan item 4), «ля минор · 3/8 · ♩ = 72», «→» where the piece's
    /// metre or tempo changes.
    static func memo(_ stretch: HarmonyMap.Stretch, _ map: DnaMap, _ text: UIText) -> PieceMemo {
        var memo = PieceMemo(map: map, text: text)
        if !stretch.key.isEmpty { memo.key = stretch.key }
        return memo
    }

    /// The memo's heading read out with the names of its parts: «Тональность: ля минор. Размер и темп: 3/8 · ♩ = 72».
    static func headingSaid(_ memo: PieceMemo, _ text: UIText) -> String {
        let timing = [memo.meter, memo.tempo].filter { !$0.isEmpty }.joined(separator: " · ")
        var said: [String] = []
        if !memo.key.isEmpty { said.append("\(text["dna.key"]): \(memo.key)") }
        if !timing.isEmpty { said.append("\(text["map.meterTempo"]): \(timing)") }
        return said.joined(separator: ". ")
    }

    /// The cells of «По порядку» a choice points at: a move's first place, a chord's bars, a bead's bar.
    static func cells(_ choice: SchemeChoice?, _ stretch: HarmonyMap.Stretch, drawn: HarmonyMap.Stretch, _ map: DnaMap) -> Set<Int> {
        switch choice {
        case .move(let id):
            guard let first = drawn.move(id)?.passages.first else { return [] }
            return Set(stretch.order.indices.filter { (first.firstBar...max(first.firstBar, first.lastBar)).contains(stretch.order[$0].bar) })
        case .chord(let id):
            return Set(stretch.order.indices.filter { stretch.order[$0].chord == id })
        case .bead(let index):
            guard let own = matched(index, from: drawn.beads, to: stretch.beads) else { return [] }
            return sounding(stretch.order, map, tick: stretch.beads[own].at).map { [$0] } ?? []
        case nil:
            return []
        }
    }

    /// The cell of «По порядку» under a touch along a row `width` wide of `count` cells (E-scheme-6: a touch between two
    /// cells takes the nearer, never none).
    static func cell(at x: Double, width: Double, count: Int) -> Int? {
        guard count > 0, width > 0 else { return nil }
        return min(count - 1, max(0, Int(x / width * Double(count))))
    }

    /// A step of a move on the keys: the notes sounding, the notes the hand left (dashed), and an arc from each left
    /// note to the nearest one it went to (the proposal's card, tools/shots.cjs `keyboard`); `written` where the hand is the
    /// left hand's block chords as written (the move's `handWritten`), drawn in ink rather than the composed plum.
    struct Keys: Equatable {
        struct Arc: Equatable {
            var from: Int
            var to: Int
        }

        var sounding: [Int]
        var left: [Int]
        var arcs: [Arc]
        /// The keyboard's span: the C at or below the lowest note to the B at or above the highest.
        var low: Int
        var high: Int
        var written = false
    }

    /// From one voicing to the next; a chord alone (no `from`) shows its notes sounding.
    static func keys(from: [Int]?, to: [Int], written: Bool = false) -> Keys? {
        let all = (from ?? []) + to
        guard let lowest = all.min(), let highest = all.max() else { return nil }
        let before = from ?? to
        let left = before.filter { !to.contains($0) }
        let came = to.filter { !before.contains($0) }
        let arcs = left.compactMap { note in
            came.min { abs($0 - note) < abs($1 - note) }.map { Keys.Arc(from: note, to: $0) }
        }
        return Keys(sounding: to, left: left, arcs: arcs, low: lowest - lowest % 12, high: highest + 11 - highest % 12, written: written)
    }

    /// A move's step `index` on the keys, from the hand's voicing before it to the next (the last step where `index` runs
    /// past it); a move of one voicing shows it sounding; nil without a hand. Written where the hand is as written.
    static func keys(of move: HarmonyMap.Move, step index: Int) -> Keys? {
        guard let last = move.hand.indices.last else { return nil }
        let to = min(max(1, index + 1), last)
        return keys(from: to > 0 ? move.hand[to - 1] : nil, to: move.hand[to], written: move.handWritten)
    }

    /// A form of a chord on the keys: the `index`-th of its forms (the last where `index` runs past them), its symbol and
    /// music-core's voicing of it; the chord's own voicing where music-core gives none for the form.
    static func form(_ chord: HarmonyMap.Chord, _ index: Int) -> (index: Int, symbol: String, voicing: [Int]) {
        let at = min(max(0, index), max(0, chord.variants.count - 1))
        let voicing = chord.voicings.indices.contains(at) ? chord.voicings[at] : chord.voicing
        return (at, chord.variants.indices.contains(at) ? chord.variants[at] : chord.symbol, voicing.isEmpty ? chord.voicing : voicing)
    }

    /// A card's or caption's words of a stretch, «Ход · раздел A»: `lettered` with the stretch's letter first, or `piece`
    /// where the piece has no form and the stretch no letter (E-scheme-13: «Ход»).
    static func words(_ stretch: HarmonyMap.Stretch, _ text: UIText, lettered: String, piece: String, _ values: String...) -> String {
        text.format(stretch.label.isEmpty ? piece : lettered, [stretch.label] + values)
    }

    /// A step read out: «ля минор → ми мажор, 5 раз».
    static func said(_ step: HarmonyMap.Step, _ stretch: HarmonyMap.Stretch, _ text: UIText) -> String {
        let name = { (id: String) in stretch.chord(id).map { $0.name.isEmpty ? $0.symbol : $0.name } ?? "" }
        return "\(name(step.from)) → \(name(step.to)), \(text.count("scheme.times", step.count))"
    }
}
