import Foundation

/// The one door to open next (v1.15 «Путь фразы», the doors lane's part 4): once the selection has sounded whole at
/// least once, the first of its doors not yet opened for it is filled (`DSItemStyle.filled`, no colour of its own). Only
/// for this session: a new selection starts over (E-doors-11). The one owner of that state (CLAUDE.md rule 3), the
/// workspace's: `start` from `selectionChanged`, `hear` from `playerMoved`, `open` from the doors (`SelectionActions`).
@MainActor
final class DoorPath: ObservableObject {
    /// Whether the selection has sounded whole since it was made.
    @Published private(set) var heard = false
    /// The doors opened for it: run, or an item of their menu chosen.
    @Published private(set) var opened: Set<SelectionActions.Action> = []
    private var hearing: WholeHearing?

    /// The door filled among `doors`: the first not opened, once the selection was heard whole; nil before.
    static func emphasised(_ doors: [SelectionActions.Action], heard: Bool, opened: Set<SelectionActions.Action>) -> SelectionActions.Action? {
        heard ? doors.first { !opened.contains($0) } : nil
    }

    /// A new selection, or none: nothing heard and no door opened yet. Changes `heard` and `opened`.
    func start(_ selection: ScoreSelection?) {
        let span = selection.map { $0.onset..<$0.end }
        guard span != hearing?.span else { return }
        hearing = span.map(WholeHearing.init)
        if heard { heard = false }
        if !opened.isEmpty { opened = [] }
    }

    /// Where the music is now: the selection heard whole once it has been. Changes `heard`.
    func hear(_ tick: Double, playing: Bool) {
        guard var hearing, !hearing.heard else { return }
        hearing.hear(tick, playing: playing)
        self.hearing = hearing
        if hearing.heard { heard = true }
    }

    /// A door opened for the selection. Changes `opened`.
    func open(_ door: SelectionActions.Action) {
        if !opened.contains(door) { opened.insert(door) }
    }
}

/// Whether a span has sounded whole (pure, `DoorPathTests`): the playing began within `slack` of its start and reached
/// within `slack` of its end, or came round from there to its start, as Цикл loops it. A seek or a stop on the way starts
/// over.
struct WholeHearing: Equatable {
    /// A sixteenth at 480 ticks a quarter: the music polled 30 times a second still lands inside it below 450 bpm.
    static let slack = 120.0
    let span: Range<Double>
    private(set) var heard = false
    private var began = false
    private var last: Double?

    init(_ span: Range<Double>) {
        self.span = span
    }

    mutating func hear(_ tick: Double, playing: Bool) {
        defer { last = playing ? tick : nil }
        guard !heard else { return }
        guard playing else {
            began = false
            return
        }
        let nearEnd = span.upperBound - Self.slack
        let cameRound = last.map { $0 >= nearEnd - Self.slack && tick < $0 } ?? false
        if began, tick >= nearEnd || cameRound {
            heard = true
            return
        }
        // Outside the span, or moved back within it by hand: listening starts over.
        if !span.contains(tick) || (last.map { tick < $0 } ?? false) { began = false }
        if span.contains(tick), tick < span.lowerBound + Self.slack { began = true }
    }
}
