import Combine
import Foundation

/// The arrows beside the place in the shelf's middle (kit rules, «Полка „Место в центре“», 23.12; canvas PS-01…PS-03;
/// brief 4.3.12, 7.23): the own phrase, or the part, each leads to, whose number it shows, and going there. Where an arrow
/// goes is music-core's rule (`phrases.neighbour`, Andrei's answer 2 of 21.12): from the place, by parts only while the
/// place is a part; with no place from the own phrase the cursor stands in, which the shelf offers between them, else
/// from the cursor. It asks music-core only as the place, the phrases or the phrase at the cursor change, never as the
/// cursor moves.
@MainActor
final class PolkaPhraseArrows: ObservableObject {
    enum Leads: Equatable {
        case to(PhrasePlace)
        /// No own phrases (none are read yet, too), or none further that way.
        case nowhere(why: String)
    }

    @Published private(set) var before: Leads
    @Published private(set) var after: Leads
    /// Shows a notice; set once by the session.
    var tell: ((PolkaSessionNotice) -> Void)?
    /// Told that an arrow is about to choose a phrase (true), and that it has (false); set once by the session.
    var choosing: ((Bool) -> Void)?
    private let score: ScoreController
    private let player: Player
    private let atCursor: PolkaPlaceAtCursor
    private let text: UIText
    /// The latest reading: one overtaken by another is not shown.
    private var asked = 0
    private var following: Set<AnyCancellable> = []

    init(score: ScoreController, player: Player, atCursor: PolkaPlaceAtCursor, text: UIText) {
        self.score = score
        self.player = player
        self.atCursor = atCursor
        self.text = text
        before = .nowhere(why: text["polkaPiece.noOwnPhrases"])
        after = .nowhere(why: text["polkaPiece.noOwnPhrases"])
    }

    /// What follows the place, the phrases and the phrase at the cursor. Once, from the owner's `wire`.
    func wire() {
        score.selectionModel.$selection.map { $0.map { $0.onset..<$0.end } }.removeDuplicates().sink { [weak self] _ in self?.changed() }
            .store(in: &following)
        score.selectionModel.$phrases.removeDuplicates().sink { [weak self] _ in self?.changed() }.store(in: &following)
        atCursor.$found.map { found -> PhrasePlace? in
            guard case .place(.phrase(let own)) = found else { return nil }
            return own
        }.removeDuplicates().sink { [weak self] _ in self?.changed() }.store(in: &following)
    }

    /// The phrase an arrow leads to becomes the place, a new place as any other, so the cursor goes to its start and the
    /// notes go to it (`ScoreController.select`); where there is none a notice says why. While the notes are hidden, or
    /// open after a try, it arrives with its notes hidden (`choosing`). Changes the place, or shows a notice.
    func go(after: Bool) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        Task {
            switch await leads(after: after) {
            case .to(let place):
                choosing?(true)
                await score.select(.span(place.span))
                choosing?(false)
            case .nowhere(let why):
                tell?(PolkaSessionNotice(text: why))
            }
        }
    }

    /// Both arrows read again, on the next turn of the main queue, when what changed has its new value.
    private func changed() {
        asked += 1
        let now = asked
        Task {
            guard now == asked else { return }
            let (before, after) = (await leads(after: false), await leads(after: true))
            guard now == asked else { return }
            if self.before != before { self.before = before }
            if self.after != after { self.after = after }
        }
    }

    /// Where an arrow leads now, as music-core answers.
    private func leads(after: Bool) async -> Leads {
        let model = score.selectionModel
        guard let phrases = model.phrases, !phrases.units.isEmpty, let piece = score.piece else {
            return .nowhere(why: text["polkaPiece.noOwnPhrases"])
        }
        let cursor = player.tick
        // A phrase or a part by its whole length, as music-core knows it: the place of a very long one is cut.
        let place = model.selection.map { $0.onset..<$0.end }
        let own = if let place { phrases.place(steppedFrom: place) } else { phrases.whole(at: cursor) }
        let from = own?.ticks ?? place
        guard let next = await model.neighbour(in: piece.id, of: from, cursor: cursor, after: after),
              let found = phrases.place(lying: next) else {
            return .nowhere(why: text[after ? "polkaPiece.lastPhrase" : "polkaPiece.firstPhrase"])
        }
        return .to(found)
    }
}
