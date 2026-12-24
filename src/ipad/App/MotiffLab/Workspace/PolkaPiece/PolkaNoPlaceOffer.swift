import Combine
import Foundation

/// «Место не выбрано» (Andrei's answer 6 of 23.12; canvas PS-07): «Повтор» touched with no place opens the strip with
/// one button, «Выбрать фразу N» where the cursor stands in one of the musician's own phrases, else «Выбрать строку
/// N–M», the system with the cursor, whose edges stand dashed in the notes. Chosen, it is the place as any other: the
/// repeat on, the cursor at its start, no sound. Where a panel keeps the strip thin, a notice has the same button.
/// What there is to choose is PolkaPlaceAtCursor's; this owns whether the strip offers it.
@MainActor
final class PolkaNoPlaceOffer: ObservableObject {
    /// What the open strip offers; nil while it is not open for this.
    @Published private(set) var offer: PolkaPlaceAtCursor.Found?
    /// Tells the notice where the strip cannot open; set once by the session.
    var tell: ((PolkaSessionNotice) -> Void)?
    private let score: ScoreController
    private let atCursor: PolkaPlaceAtCursor
    private let player: Player
    private let strip: PolkaStripModel
    private let text: UIText
    private var following: Set<AnyCancellable> = []

    init(score: ScoreController, player: Player, strip: PolkaStripModel, atCursor: PolkaPlaceAtCursor, text: UIText) {
        self.score = score
        self.player = player
        self.strip = strip
        self.atCursor = atCursor
        self.text = text
    }

    /// What follows the strip and the cursor: the offer goes with the strip, and is another as the cursor leaves it or
    /// the pages are laid out anew. Once, from the session's `wire`.
    func wire() {
        strip.$opening.removeDuplicates().filter { $0 != .held(.noPlace) }.sink { [weak self] _ in self?.show(nil) }.store(in: &following)
        atCursor.$found.sink { [weak self] found in
            if self?.offer != nil { self?.show(found) }
        }.store(in: &following)
    }

    /// «Повтор» touched with no place. Opens the strip with what to offer, or tells the notice.
    func ask() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        strip.take(.noPlace)
        guard strip.opening == .held(.noPlace) else {
            Task {
                let found = await atCursor.place()
                tell?(.noPlace(text, choose: found.map { (ticks: $0.ticks, title: title($0)) }))
            }
            return
        }
        show(atCursor.found)
    }

    /// The button, and the shelf's dashed frame: `ticks` becomes the place, a new place as any other. Changes the place,
    /// the repeat and the cursor.
    func choose(_ ticks: Range<Double>) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        Task { await score.select(ticks.lowerBound, ticks.upperBound, replaces: true) }
    }

    /// «Выбрать фразу 2», «Выбрать строку 9–17», in numerals (kit, «Такты числами»).
    func title(_ place: PolkaPlaceAtCursor.Place) -> String {
        switch place {
        case .phrase(let own): own.chooseTitle(text)
        case .line(let ticks): text.format("polkaPiece.chooseLine", player.barBeats.address(of: ticks)?.text ?? "")
        }
    }

    /// What VoiceOver says of it: «Выбрать строку, где курсор: такты 9–17».
    func spoken(_ place: PolkaPlaceAtCursor.Place) -> String {
        let beats = player.barBeats
        switch place {
        case .phrase(let own): return text.format("polkaPiece.choose.spoken", own.chooseTitle(text), own.address(in: beats).words(text))
        case .line(let ticks): return text.format("polkaPiece.chooseLine.spoken", beats.address(of: ticks)?.words(text) ?? "")
        }
    }

    /// The strip offers `now`, or nothing any more: the edges of a line offered stand dashed in the notes (an own phrase
    /// has its signs there), and go with it. Changes `offer` and the page.
    private func show(_ now: PolkaPlaceAtCursor.Found?) {
        guard offer != now else { return }
        offer = now
        Task { [score] in
            guard case .place(.line(let ticks))? = now else { return await score.scorePage.send(.placeOffer, NSNull()) }
            await score.scorePage.send(.placeOffer, ["start": ticks.lowerBound, "end": ticks.upperBound])
        }
    }
}
