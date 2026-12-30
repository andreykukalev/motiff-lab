import Combine
import Foundation
import UIKit

/// What the piece screen does of the place the shelf's dashed frame offers while none is chosen (kit behaviour, 4.4.3; canvas PS-07):
/// a line of the notes offered has its edges dashed on the page; «Повтор» touched chooses nothing and makes the frame stand out
/// for a moment (`pointed`); a touch of the frame takes the place as any other (`choose`): the repeat on, the cursor at its
/// start, no sound. What there is to take is PolkaPlaceAtCursor's.
@MainActor
final class PolkaNoPlaceOffer: ObservableObject {
    /// The dashed frame stands out now.
    @Published private(set) var pointed = false
    private let score: ScoreController
    private let atCursor: PolkaPlaceAtCursor
    private let player: Player
    private let text: UIText
    private var pointing: Task<Void, Never>?
    private var following: Set<AnyCancellable> = []

    init(score: ScoreController, player: Player, atCursor: PolkaPlaceAtCursor, text: UIText) {
        self.score = score
        self.player = player
        self.atCursor = atCursor
        self.text = text
    }

    /// The line with its edges dashed in the notes: the one `found` while the shelf offers it, so with no place `chosen`, the panels
    /// not `away` and no question where to begin (`asks`); an own phrase has its signs. nil for none.
    nonisolated static func dashed(_ found: PolkaPlaceAtCursor.Found, chosen: Bool, away: Bool, asks: Bool) -> Range<Double>? {
        guard !chosen, !away, !asks, case .place(.line(let ticks)) = found else { return nil }
        return ticks
    }

    /// A place chosen ends the moment `pointed`; the edges follow what the shelf offers, told again to a page that shows anew. Once,
    /// from the session's `wire`.
    func wire(panels: PolkaPanelsAway, asLeft: PolkaPieceAsLeft) {
        let chosen = score.selectionModel.$selection.map { $0 != nil }.removeDuplicates()
        chosen.filter { $0 }.sink { [weak self] _ in self?.end() }.store(in: &following)
        atCursor.$found.combineLatest(chosen, panels.$away, asLeft.asks)
            .map { found, chosen, away, asks in Self.dashed(found, chosen: chosen, away: away, asks: asks) }
            .removeDuplicates()
            .combineLatest(score.$shown.removeDuplicates())
            .filter { $1 }
            .sink { [weak score] line, _ in
                let place: Any = line.map { ["start": $0.lowerBound, "end": $0.upperBound] as Any } ?? NSNull()
                Task { await score?.scorePage.send(.placeOffer, place) }
            }
            .store(in: &following)
    }

    /// «Повтор» touched with no place: the frame stands out for the kit's moment, and VoiceOver hears what it offers. Changes
    /// `pointed`.
    func ask() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        pointing?.cancel()
        pointing = Task {
            let found = await atCursor.place()
            guard !Task.isCancelled, score.selectionModel.selection == nil else { return }
            UIAccessibility.post(notification: .announcement, argument: said(found))
            pointed = true
            try? await Task.sleep(for: .seconds(PolkaShelfMeasure.offerPointed))
            if !Task.isCancelled { end() }
        }
    }

    /// The shelf's dashed frame touched: `ticks` becomes the place, a new place as any other. Changes the place,
    /// the repeat and the cursor.
    func choose(_ ticks: Range<Double>) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        Task { await score.select(ticks.lowerBound, ticks.upperBound, replaces: true) }
    }

    /// What VoiceOver hears: «Место не выбрано. Выбрать строку, где курсор: такты 9–17», or how a place is chosen where there is
    /// nothing to take.
    func said(_ found: PolkaPlaceAtCursor.Place?) -> String {
        let beats = player.barBeats
        let offer = switch found {
        case .phrase(let own): text.format("polkaPiece.choose.spoken", own.chooseTitle(text), own.address(in: beats).words(text))
        case .line(let ticks): text.format("polkaPiece.chooseLine.spoken", beats.address(of: ticks)?.words(text) ?? "")
        case nil: text["polkaPiece.strip.noPlace.how"]
        }
        return text["polkaPiece.strip.noPlace"] + ". " + offer
    }

    private func end() {
        pointing?.cancel()
        pointing = nil
        if pointed { pointed = false }
    }
}
