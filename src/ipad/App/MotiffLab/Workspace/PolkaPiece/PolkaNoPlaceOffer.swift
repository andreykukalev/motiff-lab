import Combine
import Foundation

/// «Место не выбрано» (Andrei's answer 6 of 23.12; canvas PS-07): «Повтор» touched with no place opens the strip with
/// one button, «Выбрать фразу N» where the cursor stands in one of the musician's own phrases, else «Выбрать строку
/// N–M», the system with the cursor, whose edges stand dashed in the notes. Chosen, it is the place as any other: the
/// repeat on, the cursor at its start, no sound. Where a panel keeps the strip thin, a notice has the same button.
/// The one owner of what is offered.
@MainActor
final class PolkaNoPlaceOffer: ObservableObject {
    /// What the button makes the place.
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

    enum Offer: Equatable {
        /// The page is asked for its systems.
        case reading
        case place(Place)
        /// The page has no bars to offer (a PDF with no notes read): the strip says how to choose.
        case nothing
    }

    /// What the open strip offers; nil while it is not open for this.
    @Published private(set) var offer: Offer?
    /// Tells the notice where the strip cannot open; set once by the session.
    var tell: ((PolkaSessionNotice) -> Void)?
    private let score: ScoreController
    private let player: Player
    private let strip: PolkaStripModel
    private let text: UIText
    private var following: Set<AnyCancellable> = []

    init(score: ScoreController, player: Player, strip: PolkaStripModel, text: UIText) {
        self.score = score
        self.player = player
        self.strip = strip
        self.text = text
    }

    /// What follows the strip, the cursor and the pages: the offer goes with the strip, and is read again where the
    /// cursor leaves it or the pages are laid out anew (another size of the notes, the iPad turned). Once, from the
    /// session's `wire`.
    func wire() {
        strip.$opening.removeDuplicates().filter { $0 != .held(.noPlace) }.sink { [weak self] _ in self?.end() }.store(in: &following)
        player.$tick.removeDuplicates().sink { [weak self] tick in
            if self?.holds(at: tick) == false { self?.readAgain() }
        }.store(in: &following)
        score.$pages.map { [$0.count, $0.layout] }.removeDuplicates().sink { [weak self] _ in self?.readAgain() }.store(in: &following)
        score.$shown.removeDuplicates().filter { $0 }.sink { [weak self] _ in self?.readAgain() }.store(in: &following)
    }

    /// «Повтор» touched with no place. Opens the strip and reads what to offer, or tells the notice.
    func ask() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        strip.take(.noPlace)
        guard strip.opening == .held(.noPlace) else {
            Task {
                let found = await find()
                tell?(.noPlace(text, choose: found.map { (ticks: $0.ticks, title: title($0)) }))
            }
            return
        }
        if offer == nil { offer = .reading }
        readAgain()
    }

    /// The button: `ticks` becomes the place, a new place as any other. Changes the place, the repeat and the cursor.
    func choose(_ ticks: Range<Double>) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        Task { await score.select(ticks.lowerBound, ticks.upperBound, replaces: true) }
    }

    /// «Выбрать фразу 2», «Выбрать строку 9–17», in numerals (kit, «Такты числами»).
    func title(_ place: Place) -> String {
        switch place {
        case .phrase(let own): own.chooseTitle(text)
        case .line(let ticks): text.format("polkaPiece.chooseLine", player.barBeats.address(of: ticks)?.text ?? "")
        }
    }

    /// What VoiceOver says of it: «Выбрать строку, где курсор: такты 9–17».
    func spoken(_ place: Place) -> String {
        let beats = player.barBeats
        switch place {
        case .phrase(let own): return text.format("polkaPiece.choose.spoken", own.chooseTitle(text), own.address(in: beats).words(text))
        case .line(let ticks): return text.format("polkaPiece.chooseLine.spoken", beats.address(of: ticks)?.words(text) ?? "")
        }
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

    /// Whether the offer is still the one for a cursor at `tick`: an own phrase goes before the line.
    private func holds(at tick: Double) -> Bool {
        let own = ownPhrase(at: tick)
        switch offer {
        case .place(.phrase(let offered))?: return own == offered
        case .place(.line(let ticks))?: return own == nil && ticks.contains(tick)
        case .nothing?: return own == nil
        case .reading?, nil: return true
        }
    }

    private func ownPhrase(at tick: Double) -> PhrasePlace? {
        score.selectionModel.phrases?.whole(at: tick)
    }

    private func find() async -> Place? {
        if let own = ownPhrase(at: player.tick) { return .phrase(own) }
        let bars = await PolkaPieceBarFrame.all(in: score)
        return Self.line(at: player.tick, bars: bars, beats: player.barBeats).map(Place.line)
    }

    /// The offer read for the cursor and the pages as they are, and its edges drawn. Changes `offer` while it stands.
    private func readAgain() {
        guard offer != nil else { return }
        Task {
            let found = await find()
            guard offer != nil else { return }
            let now = found.map(Offer.place) ?? .nothing
            if offer != now { offer = now }
            await draw(found)
        }
    }

    /// The strip is not open for it any more: the offer and its edges go.
    private func end() {
        guard offer != nil else { return }
        offer = nil
        Task { await draw(nil) }
    }

    /// The edges of the system offered, dashed in the notes; an own phrase has its signs there.
    private func draw(_ place: Place?) async {
        guard case .line(let ticks)? = place else { return await score.scorePage.send(.placeOffer, NSNull()) }
        await score.scorePage.send(.placeOffer, ["start": ticks.lowerBound, "end": ticks.upperBound])
    }
}
