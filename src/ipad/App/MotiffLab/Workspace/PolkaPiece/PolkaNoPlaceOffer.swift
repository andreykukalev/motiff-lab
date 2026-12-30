import Combine
import Foundation

/// «Место не выбрано» (Andrei's answer 6 of 23.12; canvas PS-07): «Повтор» touched with no place is told so in a notice with
/// one button, «Выбрать фразу N» where the cursor stands in one of the musician's own phrases, else «Выбрать строку
/// N–M», the system with the cursor, whose edges stand dashed in the notes while the notice shows. Chosen, it is the place as
/// any other: the repeat on, the cursor at its start, no sound. What there is to choose is PolkaPlaceAtCursor's.
@MainActor
final class PolkaNoPlaceOffer {
    /// Where the notice is told; set once by the session.
    weak var told: PolkaTold?
    private let score: ScoreController
    private let atCursor: PolkaPlaceAtCursor
    private let player: Player
    private let text: UIText
    /// The edges of a line stand dashed in the notes.
    private var dashed = false
    private var following: AnyCancellable?

    init(score: ScoreController, player: Player, atCursor: PolkaPlaceAtCursor, text: UIText) {
        self.score = score
        self.player = player
        self.atCursor = atCursor
        self.text = text
    }

    /// The dashed edges follow the notice `told`. Once, from the session's `wire`.
    func wire(_ told: PolkaTold) {
        self.told = told
        following = told.$notice.sink { [weak self] notice in
            if case .choosePlace? = notice?.offer { return }
            self?.dash(nil)
        }
    }

    /// «Повтор» touched with no place. Tells the notice.
    func ask() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        Task {
            let found = await atCursor.place()
            told?.show(.noPlace(text, choose: found.map { .init(ticks: $0.ticks, title: title($0), spoken: spoken($0)) }))
            // An own phrase has its signs in the notes.
            if case .line(let ticks)? = found { dash(ticks) } else { dash(nil) }
        }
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

    /// The edges of a line offered dashed in the notes, or gone. Changes the page.
    private func dash(_ line: Range<Double>?) {
        guard dashed || line != nil else { return }
        dashed = line != nil
        let place: Any = line.map { ["start": $0.lowerBound, "end": $0.upperBound] as Any } ?? NSNull()
        Task { [score] in await score.scorePage.send(.placeOffer, place) }
    }
}
