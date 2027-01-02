import Combine
import UIKit

/// «Падающие ноты», the panel at the notes' foot (behavior.ru.md, part 9, «Падающие ноты и ритм двух
/// рук»; canvas IN-05…IN-10): whether it is open and which of its two views it shows under the usual sheet of notes, the
/// notes falling on the keyboard (PolkaLanesModel) or the two hands' rhythm (PolkaHandsRhythm). It owns that choice, the
/// falling notes at each opening unless the rhythm is asked for, and tells the two what to show: the
/// chosen place, round and round or, «Повтор» off, once (`PlaybackModel.Event.once`); with none chosen the piece from the sound's line on.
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
    /// What it was opened from, where it is not the notes: its closing leads back there.
    private var back: (() -> Void)?
    /// Where the cursor is as the panel opens, to be brought into view in the lower room of the notes (`takeCursor`).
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

    /// The hands that play of those the notes hold: the `chosen` one where they can be told apart.
    nonisolated static func playing(_ chosen: PlayerHands, of held: HandsHeld) -> [PlayerHands] {
        let hands = PolkaShelfHands.sounding(chosen, apart: held.canSeparate)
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

    /// It opens, and with the scale and in the `view` of every opening; `back` is where its closing leads, when not to the
    /// notes; `at`, where the cursor was sent for it.
    func present(_ view: View = .falling, at tick: Double? = nil, back: (() -> Void)? = nil) {
        guard !open else { return }
        // Opened while it was still going: what it showed is not taken over.
        hideLanes()
        self.view = view
        self.back = back
        // The notes' own way to their lower room is the frame's (PolkaFrameMotion); from another source of the piece they come with the panel already there.
        let crossing = back.map { _ in PolkaViewCrossing.shared.begin(in: score.webView.window) }
        opensAt = tick ?? player.tick
        open = true
        player.apply(.once(true))
        showLanes()
        notesStand(crossing)
    }

    /// The cursor to bring into view as the notes get their lower room, once (PolkaCarriedScore); nil: it was brought.
    func takeCursor() -> Double? {
        defer { opensAt = nil }
        return open ? opensAt : nil
    }

    /// Where the frame laid the notes out with no motion of theirs, the cursor is brought into view here; then the former view goes. Beside a motion it
    /// waits longer than the frame does for its notes (`PolkaFrameMotion.patience`, begun a frame later), so the two never move them together.
    private func notesStand(_ crossing: Int?) {
        Task { [weak self, score] in
            try? await Task.sleep(for: crossing == nil ? PolkaFrameMotion.patience * 2 : PolkaFrameMotion.patience)
            if let tick = self?.takeCursor() { await PolkaCarriedScore(score: score).still { await score.reveal(tick) } }
            if let crossing { PolkaViewCrossing.shared.arrive(crossing) }
        }
    }

    /// One of the two views, in the open panel or as it opens.
    func show(_ view: View) {
        guard open else { return present(view) }
        guard view != self.view else { return }
        self.view = view
        showLanes()
    }

    /// The musician closes it (its ×, its button on the shelf, Escape): back to what it was opened from.
    func close() {
        guard let back else { return leave() }
        // The notes are not seen on the way there.
        PolkaViewCrossing.shared.begin(in: score.webView.window, patience: PolkaViewCrossing.pagesPatience)
        goAway()
        back()
    }

    /// It goes for the notes to show something or for another panel; the place stays as it is.
    func leave() {
        guard open else { return }
        goAway()
    }

    private func goAway() {
        (back, open, opensAt) = (nil, false, nil)
        player.apply(.once(false))
        // The lanes are seen until they are under the screen's foot.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(PolkaMotion.panel))
            if let self, !open { hideLanes() }
        }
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
        if let place { falling.show(place, cycle ? .round : .placeOnce) } else { falling.show(player.barBeats.whole, .piece) }
        handsInferred = player.handsHeld.inferred
        if view == .hands {
            hands.show(place) { [weak self] inferred in self?.handsInferred = inferred }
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
