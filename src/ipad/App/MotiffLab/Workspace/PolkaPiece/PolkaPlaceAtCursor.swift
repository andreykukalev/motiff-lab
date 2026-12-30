import Combine
import Foundation

/// What the musician may take in work where no place is chosen (kit rules, «Полка „Место в центре“», 23.12; canvas PS-03,
/// PS-07; brief 4.3.14): the own phrase the cursor stands in, whole, else the line of the notes it is on. The one owner of
/// it: the shelf's middle, the notice's «Выбрать …» and the panels' «Место не выбрано» read it here.
///
/// It follows the cursor all the time, also while the piece sounds, and publishes only where what is found changes, at a
/// phrase's or a line's edge, so nothing is drawn again between two of them. The lines are read from the page once for
/// each layout and kept: a moving cursor never asks the page. While a place is chosen nothing is offered, and it rests.
@MainActor
final class PolkaPlaceAtCursor: ObservableObject {
    enum Place: Equatable {
        case phrase(PhrasePlace)
        /// The system with the cursor, from its first bar's start to its last one's end.
        case line(Range<Double>)

        /// The span chosen.
        var ticks: Range<Double> {
            switch self {
            case .phrase(let own): own.span
            case .line(let ticks): ticks
            }
        }
    }

    enum Found: Equatable {
        /// The page is asked for its systems, or has not drawn them yet.
        case reading
        case place(Place)
        /// The page has no bars to offer (a PDF with no notes read).
        case nothing
    }

    @Published private(set) var found = Found.reading
    private let score: ScoreController
    private let player: Player
    /// The bars as the page drew them, for this layout; nil until they are read.
    private var bars: [PolkaPieceBarFrame]?
    private var reading: Task<Void, Never>?
    private var following: Set<AnyCancellable> = []

    init(score: ScoreController, player: Player) {
        self.score = score
        self.player = player
    }

    /// What follows the cursor, the phrases, the place and the pages. Once, from the owner's `wire`.
    func wire() {
        let model = score.selectionModel
        // The sinks run before the value is set, so what changed comes with them.
        player.$tick.removeDuplicates().sink { [weak self] tick in
            guard let self else { return }
            follow(tick, phrases: model.phrases, chosen: model.selection != nil)
        }.store(in: &following)
        model.$phrases.removeDuplicates().sink { [weak self] phrases in
            guard let self else { return }
            follow(player.tick, phrases: phrases, chosen: model.selection != nil)
        }.store(in: &following)
        model.$selection.map { $0 != nil }.removeDuplicates().sink { [weak self] chosen in
            guard let self else { return }
            // Laid out anew while a place was chosen, the line found before is of the former layout.
            follow(player.tick, phrases: model.phrases, chosen: chosen, again: true)
        }.store(in: &following)
        // The beats are read with the hands (`Player.read`); the pages laid out anew have other lines.
        player.$handsHeld.sink { [weak self] _ in self?.again() }.store(in: &following)
        score.$pages.map { [$0.count, $0.layout] }.removeDuplicates().sink { [weak self] _ in self?.forgetLines() }
            .store(in: &following)
        score.$shown.removeDuplicates().sink { [weak self] _ in self?.forgetLines() }.store(in: &following)
    }

    /// What is at the cursor now, once the page has told its lines where they are needed; nil where there is nothing to
    /// take.
    func place() async -> Place? {
        if let own = score.selectionModel.phrases?.whole(at: player.tick) { return .phrase(own) }
        if bars == nil { await read() }
        return Self.line(at: player.tick, bars: bars ?? [], beats: player.barBeats).map(Place.line)
    }

    /// The system the `cursor` is on among the `bars` as the page drew them, whole; of a system longer than a place may be
    /// (`ScoreSelection.mostBars`) as many bars as it may from the cursor's. nil before the page has drawn any.
    nonisolated static func line(at cursor: Double, bars: [PolkaPieceBarFrame], beats: BarBeats) -> Range<Double>? {
        guard let line = (bars.filter { $0.tick <= cursor }.max { $0.tick < $1.tick } ?? bars.first)?.line,
              let end = beats.bars.last?.end else { return nil }
        let ticks = bars.filter { $0.line == line }.map(\.tick)
        guard let start = ticks.min(), let last = ticks.max() else { return nil }
        let next = bars.map(\.tick).filter { $0 > last }.min() ?? end
        guard start < next, let address = beats.address(of: start..<next)?.bars else { return nil }
        guard address.count > ScoreSelection.mostBars, let bar = beats.at(cursor)?.bar else { return start..<next }
        return beats.span(bars: bar...min(bar + ScoreSelection.mostBars - 1, address.upperBound))
    }

    /// The cursor is at `tick`, among these phrases, with a place `chosen` or none. While it is still in the line found
    /// nothing is looked for, unless what the line is read from changed (`again`). Changes `found`, and asks the page
    /// for its lines where they are needed and not read.
    private func follow(_ tick: Double, phrases: PiecePhrases?, chosen: Bool, again: Bool = false) {
        guard !chosen else { return }
        if let own = phrases?.whole(at: tick) { return publish(.place(.phrase(own))) }
        let holds = if case .place(.line(let ticks)) = found { ticks.contains(tick) } else { false }
        guard let bars else {
            // The line of the layout before stays until the new one is read.
            if !holds { publish(.reading) }
            reading = reading ?? Task { await read() }
            return
        }
        if holds, !again { return }
        publish(Self.line(at: tick, bars: bars, beats: player.barBeats).map { .place(.line($0)) } ?? .nothing)
    }

    /// What is at the cursor looked for again.
    private func again() {
        follow(player.tick, phrases: score.selectionModel.phrases, chosen: score.selectionModel.selection != nil, again: true)
    }

    /// The pages are drawn, or laid out anew: their lines are read again where one is needed.
    private func forgetLines() {
        bars = nil
        // On the next turn: the sink runs before the pages' own value is set.
        Task { again() }
    }

    /// Reads the lines from the page (none before it has drawn any) and finds the place at the cursor again. Changes
    /// `bars` and `found`.
    private func read() async {
        let layout = drawn
        let read = score.shown ? await PolkaPieceBarFrame.all(in: score) : []
        // Laid out anew meanwhile: these are of the layout before.
        guard layout == drawn else { return await self.read() }
        reading = nil
        bars = read
        again()
    }

    /// The layout the page shows: what its lines are of.
    private var drawn: [Int] { [score.pages.count, score.pages.layout, score.shown ? 1 : 0] }

    private func publish(_ now: Found) {
        if found != now { found = now }
    }
}
