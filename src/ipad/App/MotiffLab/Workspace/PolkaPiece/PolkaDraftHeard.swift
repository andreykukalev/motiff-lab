import Foundation

/// What the draft's player has: a row alone, or what is written and a try turn by turn (`drafts.open` with "inTurn"), one after another on one
/// line of time. Pure: whose turn it is at a moment of the sound, and where the same moment is in what sounds next.
struct PolkaDraftHeard: Equatable, Sendable {
    let rows: [PolkaDraftRow]
    let turns: [DraftTurn]
    /// Where the sound went on from as this took the place of what sounded before.
    private(set) var from: Double = 0

    /// What was `asked` for, with music-core's `turns`; without them the row alone.
    init(_ asked: PolkaDraftChoice.Asked, turns: [DraftTurn]?) {
        rows = [asked.row] + (asked.beside.map { [$0] } ?? [])
        self.turns = turns ?? [DraftTurn(variant: asked.row.variant, onset: 0, end: asked.row.end, at: 0)]
    }

    /// Its length in ticks.
    var end: Int { turns.last.map { $0.at + $0.end - $0.onset } ?? 0 }

    /// Whose turn it is at the sound's `tick`.
    func turn(at tick: Double) -> DraftTurn? {
        turns.last { Double($0.at) <= tick } ?? turns.first
    }

    /// This, going on at the moment `tick` of `before`: in the same row where it is heard here too, else at the same written moment of another;
    /// from the start where one of them goes at a pace of its own.
    func after(_ before: PolkaDraftHeard?, at tick: Double) -> PolkaDraftHeard {
        var next = self
        next.from = before.flatMap { same($0, tick) } ?? 0
        return next
    }

    private func same(_ before: PolkaDraftHeard, _ tick: Double) -> Double? {
        guard let turn = before.turn(at: tick), let row = before.rows.first(where: { $0.variant == turn.variant }) else { return nil }
        let own = Double(turn.onset) + tick - Double(turn.at)
        let nearest = rows.filter { $0.variant == row.variant } + rows.filter { $0.variant != row.variant }
        return nearest.lazy.compactMap { next in (next.variant == row.variant && next.bars == row.bars ? own : row.tick(own, in: next)).flatMap { place($0, of: next) } }.first
    }

    /// Where the tick `own` of a row is heard.
    func place(_ own: Double, of row: PolkaDraftRow) -> Double? {
        turns.last { $0.variant == row.variant && Double($0.onset) <= own }.map { Double($0.at) + own - Double($0.onset) }
    }
}
