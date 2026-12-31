import Foundation

/// The rows of the draft's sheet in the musician's words (canvas DR-21, DR-22): «Написано» with its bars and the tries under it,
/// or the one try while nothing is changed; the notes of the recording beside; and, in the place of the tries, the one offered. Pure, from `drafts.lanes`: the sheet, the shelf and VoiceOver say the same.
struct PolkaDraftRow: Equatable, Sendable, Identifiable {
    /// The id `drafts.open` takes.
    let variant: String
    /// A try's number, from 1; nil for what is written.
    let number: Int?
    let title: String
    /// The title is the musician's own name for it.
    let own: Bool
    /// The bars of what is written, or what the try changes.
    let detail: String
    let size: String
    let end: Int
    let bars: [DraftLanesAnswer.Bar]
    let differences: [DraftLanesAnswer.Difference]
    /// It cannot stand in the piece; `why`, in music-core's words.
    let apart: Bool
    var why = ""
    /// It stands there now.
    var stands = false
    /// The try as words name it: «проба 1», «проба «тяжёлый бас»».
    var said = ""
    /// «Проба 1, левая рука аккордами, 8 тактов, 3/8, как в пьесе».
    let spoken: String

    /// A change is made in it; one of any other row makes a new try from that row.
    var changeable = false
    /// It has changes of its own.
    var changed = false
    var removable = false
    /// It has the bars of what is written, so the two can be heard bar by bar in turn.
    var sameBars = false
    /// Shown and not in the draft yet.
    var offer: DraftOffer?
    /// The assistant offered it, or it was put on its offer.
    var assistant = false
    /// The notes recognised in the recording beside: a row to see and hear, no try.
    var heard = false
    var accompaniment: DraftLanesAnswer.Accompaniment?

    var offered: Bool { offer != nil }

    /// It is kept in the draft as a row of its own, so a new try can be made from it.
    var kept: Bool { !offered && !heard }

    var id: String { variant }

    /// Its bars and meter, «≠» before those that are not the piece's.
    var sizeShown: String { apart ? "≠ \(size)" : size }

    /// What a try's «•••» offers (canvas B-33).
    enum Action: String, CaseIterable, Sendable {
        case name, copy, back, remove
    }

    /// Those that do something with it, in the menu's order; none for what is written.
    var actions: [Action] {
        guard number != nil, kept else { return [] }
        return Action.allCases.filter {
            switch $0 {
            case .name: changeable
            case .copy: true
            case .back: changeable && changed
            case .remove: removable
            }
        }
    }

    /// The rows from the top; `offer`: the one `lanes` were asked with.
    static func rows(of lanes: DraftLanesAnswer, offer: DraftOffer? = nil, _ text: UIText) -> [PolkaDraftRow] {
        let tries = lanes.tries.map { row(of: $0, $0.variant == DraftOffer.row ? offer : nil, text) }
        let beside = lanes.recording?.row.map { [heard($0, text)] } ?? []
        return lanes.plain ? tries + beside : [written(lanes.written, text)] + beside + tries
    }

    private static func heard(_ row: DraftLanesAnswer.Recording.Row, _ text: UIText) -> PolkaDraftRow {
        let (title, detail) = (text["polkaDraft.beside"], text["polkaDraft.beside.heard"])
        return PolkaDraftRow(variant: row.variant, number: nil, title: title, own: false, detail: detail, size: row.size, end: row.end, bars: row.bars, differences: [], apart: false,
                             spoken: [title, detail, text.count("polkaDraft.bars", row.bars.count)].joined(separator: ", "), heard: true)
    }

    private static func written(_ row: DraftLanesAnswer.Written, _ text: UIText) -> PolkaDraftRow {
        let bars = PolkaDraftPlace.bars(of: row)
        let title = text["polkaDraft.written"]
        return PolkaDraftRow(variant: row.variant, number: nil, title: title, own: false, detail: bars.text, size: row.size, end: row.end, bars: row.bars,
                             differences: [], apart: false, spoken: [title, bars.words(text), meters(row.bars)].joined(separator: ", "))
    }

    private static func row(of one: DraftLanesAnswer.Try, _ offer: DraftOffer?, _ text: UIText) -> PolkaDraftRow {
        let offered = offer != nil
        let title = one.name ?? one.title ?? (offered ? text["polkaDraft.offer"] : text.format("polkaDraft.try", String(one.number)))
        let detail = offered ? text["polkaDraft.offer.line"] : one.changes.isEmpty ? text["polkaDraft.unchanged"] : one.changes
        let stands = one.stands ? text["polkaTry.stands"] : one.fits ? text["polkaDraft.fits"] : one.reason ?? text["polkaDraft.apart"]
        return PolkaDraftRow(variant: one.variant, number: one.number, title: title, own: one.name != nil, detail: detail, size: one.size, end: one.end, bars: one.bars,
                             differences: one.differences, apart: !one.fits, why: one.fits ? "" : one.reason ?? text["polkaDraft.apart"], stands: one.stands,
                             said: PolkaStandingTries.words(number: one.number, name: one.name, text),
                             spoken: [title, one.assistant ? text["polkaDraft.asked"] : nil, detail, text.count("polkaDraft.bars", one.bars.count), meters(one.bars), stands].compactMap { $0 }.joined(separator: ", "),
                             changeable: one.changeable, changed: !one.changes.isEmpty || one.change?.octave != nil, removable: one.removable, sameBars: one.sameBars,
                             offer: offer, assistant: one.assistant, accompaniment: one.accompaniment)
    }

    /// The chord over each bar of an accompaniment, which a touch changes in a try of the draft.
    private func chords(_ text: UIText) -> [DraftSheetShown.Chord] {
        guard let chords = accompaniment?.chords, chords.count == bars.count else { return [] }
        return zip(chords, bars).map { chord, bar in
            let silent = chord.state != "chord"
            let sign = silent ? text["polkaDraft.chord.\(chord.state)"] : chord.symbol
            return DraftSheetShown.Chord(sign: sign, silent: silent, spoken: text.format(offered ? "polkaDraft.chord.of" : "polkaDraft.chord.change", String(bar.number), sign))
        }
    }

    /// «3/8», or every meter there is, each once, in order.
    private static func meters(_ bars: [DraftLanesAnswer.Bar]) -> String {
        bars.map { $0.meter.map(String.init).joined(separator: "/") }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            .joined(separator: ", ")
    }

    /// Where the tick of this row is in `other`: the same written moment; nil where one of them goes at a pace of its own.
    func tick(_ tick: Double, in other: PolkaDraftRow) -> Double? {
        guard let bar = bars.last(where: { Double($0.onset) <= tick }), let at = bar.at, let atEnd = bar.atEnd else { return nil }
        let written = Double(at) + (tick - Double(bar.onset)) * Double(atEnd - at) / Double(max(bar.end - bar.onset, 1))
        guard let there = other.bars.last(where: { $0.at.map { Double($0) <= written } ?? false }), let from = there.at, let to = there.atEnd else { return nil }
        return Double(there.onset) + (written - Double(from)) * Double(there.end - there.onset) / Double(max(to - from, 1))
    }

    /// «Проба 1: назвать, новая проба от неё, вернуть к написанному, удалить».
    private func more(_ text: UIText) -> String {
        actions.isEmpty ? "" : text.format("polkaDraft.try.more", title, actions.map { text["polkaDraft.try.\($0.rawValue).spoken"] }.joined(separator: ", "))
    }

    /// What VoiceOver says of its card: that it stands in the piece, or what a touch does.
    private func card(_ text: UIText) -> String {
        if number == nil { return "" }
        return stands ? text["polkaTry.stands.here"] : text.format(apart ? "polkaTry.apart.spoken" : "polkaTry.put.spoken", said, size)
    }

    /// The row on the sheet, with where its notes are.
    /// `edited`: the elements of the notes changed by hand, after its `ids`.
    func shown(_ notes: DraftNotationAnswer.Row, edited: [String], _ text: UIText) -> DraftSheetShown.Row {
        // The assistant's offer goes by whose it is until it has a name.
        let named = !(offered && assistant && accompaniment == nil)
        return DraftSheetShown.Row(variant: variant, document: notes.document, staves: notes.staves, lines: notes.lines, onsets: notes.onsets, bars: bars,
                            edited: edited.map { notes.ids + $0 }, differences: differences, title: named ? title : "", own: own, detail: detail, written: number == nil && !heard, more: more(text), size: stands ? text["polkaTry.here"] : size,
                            apart: apart, why: why, stands: stands, card: card(text), back: stands ? text.format("polkaTry.back.spoken", said) : "", spoken: spoken,
                            play: text.format("polkaDraft.play", title), pause: text.format("polkaDraft.pause", title),
                            offer: offered, asked: assistant ? text["polkaDraft.asked"] : "", heard: heard, chords: chords(text))
    }
}

/// The bars of the piece a draft's place was taken from.
enum PolkaDraftPlace {
    static func bars(of written: DraftLanesAnswer.Written) -> BarSpan {
        BarSpan(written.bars.first?.number ?? 1, written.bars.last?.number ?? 1)
    }
}
