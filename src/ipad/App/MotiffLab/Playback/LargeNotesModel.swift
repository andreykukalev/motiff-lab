import Combine

/// How large the place's notes are in «Ноты крупно» (canvas IN-11): fitted to the screen until the musician makes them
/// smaller or larger, then held at that scale, for another place too, until «Авто»; kept while the piece is open. It owns
/// the choice and the card's room as the page tells it; who engraves the card (FocusModel) reads both, is told when either
/// changes (`changed`) and says what came of it (`show`).
@MainActor
final class LargeNotesModel: ObservableObject {
    @Published private(set) var size = LargeSize.auto
    /// The scale the card shows, and those next to it; nil until a card is engraved.
    @Published private(set) var fit: LargeNotes.Fit?
    /// The card's room and options now; nil until the page gives them.
    private(set) var card: CardLayout?
    /// The card is to be engraved again.
    var changed: (() -> Void)?

    /// The card opened as the page gives it: who opens it engraves it then, so nothing is told.
    func open(_ card: CardLayout) {
        self.card = card
    }

    /// The card in another room.
    func take(_ card: CardLayout) {
        guard card != self.card else { return }
        self.card = card
        changed?()
    }

    /// The card engraved shows this.
    func show(_ fit: LargeNotes.Fit) {
        self.fit = fit
    }

    /// «−»: the next size down, on fewer lines.
    func shrink() {
        hold(fit?.smaller)
    }

    /// «+»: the next size up, on more lines.
    func grow() {
        hold(fit?.larger)
    }

    /// «Авто»: fitted to the screen again.
    func fitAgain() {
        choose(.auto)
    }

    private func hold(_ scale: Double?) {
        guard let scale else { return }
        choose(.held(scale))
    }

    private func choose(_ size: LargeSize) {
        guard size != self.size else { return }
        self.size = size
        changed?()
    }
}
