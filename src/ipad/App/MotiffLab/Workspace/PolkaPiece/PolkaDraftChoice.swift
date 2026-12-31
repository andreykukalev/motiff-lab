import Foundation

/// What of the draft's sheet is chosen: a row, or a try compared with what is written (canvas DR-04, DR-06; instruction of 29.12, part 3,
/// «Сравнить»): always these two, never two tries. How they take turns stays from one pair to another. Pure: what is chosen of
/// which rows is told with each call.
struct PolkaDraftChoice: Equatable, Sendable {
    /// How the two take turns, as `drafts.open`'s "inTurn" names it.
    enum Turns: String, CaseIterable, Sendable {
        case whole, bars
    }

    /// The row chosen, by its variant; the try while it is compared.
    private(set) var row: String?
    private(set) var comparing = false
    private(set) var turns = Turns.whole
    /// The try compared last.
    private var compared: String?

    /// The tries what is written can be compared with, from the top; none while the one try is as written, which there is nothing to compare with.
    static func tries(of rows: [PolkaDraftRow]) -> [PolkaDraftRow] {
        rows.contains { $0.number == nil && !$0.heard } ? rows.filter { $0.number != nil } : []
    }

    /// The row chosen among `rows` just read: the first of `wanted` that is there, else the last try; never the recording's notes, which nobody chose.
    static func settled(on wanted: [String?], in rows: [PolkaDraftRow]) -> String? {
        wanted.lazy.compactMap { one in rows.first { $0.variant == one } }.first?.variant ?? rows.last { !$0.heard }?.variant
    }

    /// The try a comparison is with, or would be: the one compared last, else the row chosen, else the last one.
    func partner(in rows: [PolkaDraftRow]) -> PolkaDraftRow? {
        let tries = Self.tries(of: rows)
        return [compared, row].lazy.compactMap { one in tries.first { $0.variant == one } }.first ?? tries.last
    }

    /// Whether the try can take turns with what is written so: bar by bar only over the same bars.
    static func can(_ turns: Turns, with row: PolkaDraftRow?) -> Bool { turns == .whole || row?.sameBars == true }

    /// How the pair takes turns: the whole place where the try's bars do not let it go bar by bar.
    func turns(in rows: [PolkaDraftRow]) -> Turns { Self.can(turns, with: partner(in: rows)) ? turns : .whole }

    /// A row chosen. While two are compared a try takes the other's place in the pair, and what is written is heard alone.
    mutating func choose(_ variant: String, in rows: [PolkaDraftRow]) {
        row = variant
        comparing = comparing && Self.tries(of: rows).contains { $0.variant == variant }
        if comparing { compared = variant }
    }

    /// What is written and a try in turn from here on: `variant`, `turns`; what is not given stays as it was.
    mutating func compare(with variant: String? = nil, turns: Turns? = nil, in rows: [PolkaDraftRow]) {
        guard let with = variant ?? partner(in: rows)?.variant, Self.tries(of: rows).contains(where: { $0.variant == with }) else { return }
        (row, compared, comparing) = (with, with, true)
        if let turns { self.turns = turns }
    }

    mutating func stop() { comparing = false }

    /// What of `rows` is to be heard; nil when the row chosen is not among them.
    func asks(of rows: [PolkaDraftRow]) -> Asked? {
        guard let chosen = rows.first(where: { $0.variant == row }) else { return nil }
        guard comparing, let written = rows.first, written.variant != chosen.variant else { return Asked(row: chosen) }
        return Asked(row: chosen, beside: written, turns: turns(in: rows))
    }

    /// A row to be heard, alone or in turn with the one `beside` it, what is written.
    struct Asked: Equatable, Sendable {
        let row: PolkaDraftRow
        var beside: PolkaDraftRow?
        var turns = Turns.whole
    }
}
