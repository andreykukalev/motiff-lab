import Combine
import UIKit

/// The window «Падающие ноты» over the notes (kit rules, «Окно над нотами»; behavior.md, part 9, «Падающие ноты и ритм двух
/// рук»; canvas IN-05…IN-10): whether it is open and which of its two views it shows under the usual sheet of notes, the
/// notes falling on the keyboard (PolkaLanesModel) or the two hands' rhythm (PolkaHandsRhythm). It owns that choice, kept
/// while the piece is open, so a window closed comes back in the view it was left in, and tells the two what to show: the
/// chosen place while it repeats; with none chosen, or «Повтор» off, the piece from the sound's line on.
@MainActor
final class PolkaFallingWindow: ObservableObject {
    enum View: Hashable, CaseIterable {
        case falling, hands
    }

    @Published private(set) var open = false
    @Published private(set) var view = View.falling
    /// The chosen place; nil for none.
    @Published private(set) var place: Range<Double>?
    /// «Повтор», as the player has it.
    private var cycle: Bool
    /// Whether the app worked out the hands shown, which the window then says.
    @Published private(set) var handsInferred = false
    /// The hands that play, the left first; none where the notes tell of no hand.
    @Published private(set) var playing: [PlayerHands] = []
    /// The falling notes, whose page shows the hands' rhythm too.
    let falling: PolkaLanesModel
    private let hands: PolkaHandsRhythm
    /// The notes as they stood when the window opened, seen under it while it is pulled down; nil over what else it leads to.
    private(set) var behind: UIView?
    /// What the window was opened from, where it is not the notes: its closing leads back there.
    private var back: (() -> Void)?
    /// The cursor is to be brought into view once the sheet over the lanes has its height.
    private var bringsPlace = false
    /// Where the cursor was just sent as the window opened, before the player says it is there.
    private var opensAt: Double?
    private let score: ScoreController
    private let player: Player
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player, text: UIText) {
        self.score = score
        self.player = player
        cycle = player.cycle
        falling = PolkaLanesModel(piece: piece, score: score, player: player)
        hands = PolkaHandsRhythm(piece: piece, player: player, roll: falling.roll, text: text)
    }

    /// What the window shows; nil while it is closed.
    var shown: View? { open ? view : nil }

    /// The place that comes round again and again: the chosen one while «Повтор» is on.
    var repeated: Range<Double>? { cycle ? place : nil }

    /// The hands that play of those the notes hold: the `chosen` one where they can be told apart.
    nonisolated static func playing(_ chosen: PlayerHands, of held: HandsHeld) -> [PlayerHands] {
        let hands = PolkaPieceHands.sounding(chosen, apart: held.canSeparate)
        return [held.left && hands != .right ? .left : nil, held.right && hands != .left ? .right : nil].compactMap { $0 }
    }

    /// Follows the place; `moved` is told after the musician led the lanes (`PolkaLanesModel.wire`). Once, with the session's
    /// own wiring.
    func wire(moved: @escaping @MainActor () -> Void) {
        score.focusModel.$playRange.map { $0?.range }.removeDuplicates().sink { [weak self] place in self?.placeChanged(place) }
            .store(in: &following)
        player.$cycle.removeDuplicates().sink { [weak self] on in self?.repeatChanged(on) }.store(in: &following)
        player.$sound.map(\.hands).combineLatest(player.$handsHeld).map { Self.playing($0, of: $1) }.removeDuplicates().assign(to: &$playing)
        falling.wire(moved: moved)
        hands.wire()
    }

    /// The piece's beats came with its sound: with no place the piece ends by them.
    func beatsRead() { showLanes() }

    // MARK: - What the musician chooses

    /// The window opens in the view it was left in; `back` is where its closing leads, when not to the notes;
    /// `at`, where the cursor was sent for it.
    func present(at tick: Double? = nil, back: (() -> Void)? = nil) {
        guard !open else { return }
        self.back = back
        opensAt = tick
        behind = back == nil ? score.webView.snapshotView(afterScreenUpdates: false) : nil
        open = true
        // The sheet gets its lower height only now (`sheetResized`).
        bringsPlace = true
        showLanes()
    }

    /// One of the two views, in the open window or as it opens.
    func show(_ view: View) {
        guard view != self.view || !open else { return }
        self.view = view
        if open { showLanes() } else { present() }
    }

    /// The musician closes the window (its ×, pulled down, its button on the shelf, Escape): back to what it was opened from.
    func close() {
        let back = self.back
        leave()
        back?()
    }

    /// The window goes for the notes to show something; the place stays as it is.
    func leave() {
        guard open else { return }
        back = nil
        open = false
        behind = nil
        bringsPlace = false
        opensAt = nil
        hideLanes()
    }

    /// The sheet over the lanes has another height: after the window opened the cursor comes into it, at whose moment the lanes stand.
    func sheetResized() {
        guard open, bringsPlace else { return }
        bringsPlace = false
        let tick = opensAt ?? player.tick
        opensAt = nil
        Task { await score.reveal(tick) }
    }

    // MARK: - What it follows

    private func placeChanged(_ place: Range<Double>?) {
        self.place = place
        showLanes()
    }

    private func repeatChanged(_ on: Bool) {
        cycle = on
        if place != nil { showLanes() }
    }

    // MARK: - Showing

    private func showLanes() {
        guard open else { return }
        if let repeated { falling.show(repeated) } else { falling.show(player.barBeats.whole, once: true) }
        handsInferred = player.handsHeld.inferred
        if view == .hands {
            hands.show(repeated) { [weak self] inferred in self?.handsInferred = inferred }
        } else {
            hands.hide()
        }
    }

    private func hideLanes() {
        falling.show(nil)
        hands.hide()
        handsInferred = false
    }
}
