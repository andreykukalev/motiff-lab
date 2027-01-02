import Combine
import UIKit

/// «Падающие ноты», the panel at the notes' foot (behavior.ru.md, part 9, «Падающие ноты и ритм двух
/// рук»; canvas IN-05…IN-10): whether it is open and which of its two views it shows under the usual sheet of notes, the
/// notes falling on the keyboard (PolkaLanesModel) or the two hands' rhythm (PolkaHandsRhythm). It owns that choice, the
/// falling notes at each opening unless the rhythm is asked for, its height (PolkaFallHeight), and tells the two what to show: the
/// chosen place, round and round or, «Повтор» off, once (`PlaybackModel.Event.once`); with none chosen the piece from the sound's line on.
@MainActor
final class PolkaFallingWindow: ObservableObject {
    enum View: Hashable, CaseIterable {
        case falling, hands
    }

    @Published private(set) var open = false
    /// The page has told how high it stands: it is seen (`seen`).
    @Published private var fits = false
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
    let height: PolkaFallHeight
    private let hands: PolkaHandsRhythm
    /// What it was opened from, where it is not the notes: its closing leads back there.
    private var back: (() -> Void)?
    private var opening: Task<Void, Never>?
    private let score: ScoreController
    private let player: Player
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player, text: UIText) {
        self.score = score
        self.player = player
        cycle = player.cycle
        falling = PolkaLanesModel(piece: piece, score: score, player: player)
        height = PolkaFallHeight(page: score.scorePage)
        hands = PolkaHandsRhythm(piece: piece, player: player, roll: falling.roll, text: text)
    }

    /// What the window shows; nil while it is closed.
    var shown: View? { open ? view : nil }

    /// What stands on the screen: what the window shows, once its height is known.
    var seen: View? { fits ? shown : nil }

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
        score.drawnPlaces.$scrolledTo.removeDuplicates().sink { [weak self] tick in
            self?.falling.look(at: tick)
            self?.hands.look(at: tick)
        }.store(in: &following)
        // Other pages, or the iPad turned: the panel is told of the lines there, once they stand.
        score.renders.tells.merge(with: height.$landscape.removeDuplicates().dropFirst().map { _ in }).sink { [weak self] in self?.linesChanged() }
            .store(in: &following)
        falling.wire(moved: moved)
        hands.wire()
    }

    /// The piece's beats came with its sound: with no place the piece ends by them.
    func beatsRead() { showLanes() }

    // MARK: - What the musician chooses

    /// It opens over the two lines on the screen, with the scale and in the `view` of every opening; `back` is where its closing leads, when not to the
    /// notes; `at`, where the cursor was sent for it, whose line is the upper one then.
    func present(_ view: View = .falling, at tick: Double? = nil, back: (() -> Void)? = nil) {
        guard !open else { return }
        // Opened while it was still going: what it showed is not taken over.
        hideLanes()
        self.view = view
        self.back = back
        // The notes' own way to their lower room is the frame's (PolkaFrameMotion); from another source of the piece they come with the panel already there.
        let crossing = back.map { _ in PolkaViewCrossing.shared.begin(in: score.webView.window) }
        open = true
        player.apply(.once(true))
        showLanes()
        // From another source the lines on the screen are not the notes' own: the cursor's stands for them.
        let first = back == nil ? tick : tick ?? player.tick
        opening = Task { [weak self, height] in
            await height.fit(at: first)
            guard !Task.isCancelled, let self else { return }
            fits = true
            if let crossing, let first { await arrives(crossing, at: first) }
        }
    }

    /// The notes come with the panel already there: laid out over it, they have the cursor's line in view, then the former view goes.
    private func arrives(_ crossing: Int, at tick: Double) async {
        try? await Task.sleep(for: PolkaFrameMotion.patience)
        if open { await PolkaCarriedScore(score: score).still { [score] in await score.reveal(tick) } }
        PolkaViewCrossing.shared.arrive(crossing)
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
        opening?.cancel()
        height.goesAway(came: fits)
        (back, open, fits) = (nil, false, false)
        player.apply(.once(false))
        // The lanes are seen until they are under the screen's foot.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(PolkaMotion.panel))
            if let self, !open { hideLanes() }
        }
    }

    // MARK: - What it follows

    private func linesChanged() {
        Task { [weak self] in
            try? await Task.sleep(for: PolkaFrameMotion.patience)
            if let self, seen != nil { await height.fitAgain(keeps: true) }
        }
    }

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
