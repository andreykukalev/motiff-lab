import Combine
import UIKit

/// The window «Падающие ноты» over the notes (kit rules, «Окно над нотами»; behavior.md, part 5, «Падающие ноты»; canvas
/// IN-05…IN-11): whether it is open and which of its three views it shows, the notes falling on the keyboard
/// (PolkaLanesModel), the two hands' rhythm (PolkaHandsRhythm), both under the usual sheet of notes, or the place's notes
/// large (the focus model's card). It owns that choice, kept while the piece is open, so a window closed comes back in the
/// view it was left in, and tells the three what to show: the chosen place; with none chosen the piece as the sound's line
/// goes through it, and large the phrase or the line the cursor is on (PolkaPlaceAtCursor).
@MainActor
final class PolkaFallingWindow: ObservableObject {
    enum View: Hashable, CaseIterable {
        case falling, hands, notes
    }

    @Published private(set) var open = false
    @Published private(set) var view = View.falling
    /// The chosen place; nil for none.
    @Published private(set) var place: Range<Double>?
    /// Whether the app worked out the hands shown, which the window then says.
    @Published private(set) var handsInferred = false
    /// The falling notes, whose page shows the hands' rhythm too.
    let falling: PolkaLanesModel
    private let hands: PolkaHandsRhythm
    /// The notes as they stood when the window opened, seen under it while it is pulled down; nil over what else it leads to.
    private(set) var behind: UIView?
    /// What the window was opened from, where it is not the notes: its closing leads back there.
    private var back: (() -> Void)?
    /// The place, or the line of the sound, is to be brought into view once the sheet over the lanes has its height.
    private var bringsPlace = false
    private let score: ScoreController
    private let player: Player
    private let text: UIText
    private var atCursor: PolkaPlaceAtCursor?
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player, text: UIText) {
        self.score = score
        self.player = player
        self.text = text
        falling = PolkaLanesModel(piece: piece, score: score, player: player)
        hands = PolkaHandsRhythm(piece: piece, player: player, roll: falling.roll, text: text)
    }

    /// What the window shows; nil while it is closed.
    var shown: View? { open ? view : nil }

    /// The usual sheet of notes stands over the lanes.
    var showsLanes: Bool { open && view != .notes }

    /// The place repeats whatever «Повтор» is: a place of the open window.
    var repeats: Bool { open && place != nil }

    /// The place's notes large hide the piece's pages.
    var hidesPages: Bool { shown == .notes }

    /// How large the place's notes are.
    var sizing: LargeNotesModel { score.focusModel.large }

    /// Follows the focus, the place and what is at the cursor; `moved` is told after the musician led the lanes
    /// (`PolkaLanesModel.wire`). Once, with the session's own wiring.
    func wire(atCursor: PolkaPlaceAtCursor, moved: @escaping @MainActor () -> Void) {
        self.atCursor = atCursor
        nameBars(by: player.barBeats)
        score.focusModel.$focused.removeDuplicates().sink { [weak self] focused in self?.focusChanged(focused) }.store(in: &following)
        score.focusModel.$playRange.map { $0?.range }.removeDuplicates().sink { [weak self] place in self?.placeChanged(place) }
            .store(in: &following)
        // The sink runs before the value is set: read on the next turn.
        atCursor.$found.sink { [weak self] _ in Task { [weak self] in await self?.liftAtCursor() } }.store(in: &following)
        // Asked for before the pages were drawn, the large notes come with them.
        score.$shown.removeDuplicates().filter { $0 }.sink { [weak self] _ in
            Task { [weak self] in if self?.hidesPages == true { self?.showLarge() } }
        }.store(in: &following)
        falling.wire(moved: moved)
        hands.wire()
    }

    /// The piece's `beats`, which come with its sound: the card is named by them, and with no place the piece ends by them.
    func nameBars(by beats: BarBeats) {
        score.focusModel.words = PolkaLargeWords(text: text, beats: beats)
        if open { showLanes() }
    }

    // MARK: - What the musician chooses

    /// The window opens in the view it was left in; `back` is where its closing leads, when not to the notes.
    func present(back: (() -> Void)? = nil) {
        guard !open else { return }
        self.back = back
        behind = back == nil ? score.webView.snapshotView(afterScreenUpdates: false) : nil
        open = true
        showView()
    }

    /// One of the three views, in the open window or as it opens.
    func show(_ view: View) {
        guard view != self.view || !open else { return }
        self.view = view
        if open { showView() } else { present() }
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
        score.focusModel.leave()
        hideLanes()
    }

    /// The sheet over the lanes has another height: after the window opened, or changed its view, the place's start or the
    /// line of the sound comes into it.
    func sheetResized() {
        guard showsLanes, bringsPlace else { return }
        bringsPlace = false
        let tick = place?.lowerBound ?? player.tick
        Task { await score.reveal(tick) }
    }

    // MARK: - What it follows

    /// The card opened by the piece coming back as it was left, or closed on the page itself.
    private func focusChanged(_ focused: Bool) {
        if focused, !open {
            view = .notes
            open = true
            // The place taken away later leaves the card open, on what is at the cursor.
            if let chosen = score.selectionModel.selection { score.focusModel.lift(chosen) }
        } else if !focused, hidesPages {
            close()
        }
    }

    private func placeChanged(_ place: Range<Double>?) {
        self.place = place
        guard open else { return }
        if hidesPages { showLarge() } else { showLanes() }
    }

    // MARK: - Showing

    private func showView() {
        if hidesPages {
            hideLanes()
            showLarge()
        } else {
            bringsPlace = true
            score.focusModel.leave()
            showLanes()
        }
    }

    /// The place's notes large, or those at the cursor.
    private func showLarge() {
        guard let chosen = score.selectionModel.selection else {
            Task { await liftAtCursor() }
            return
        }
        score.focusModel.lift(chosen)
        score.focusModel.enter()
    }

    /// With no place chosen, the phrase or the line the cursor is on, large.
    private func liftAtCursor() async {
        guard hidesPages, score.selectionModel.selection == nil, let ticks = await atCursor?.place()?.ticks,
              let bars = player.barBeats.address(of: ticks)?.bars,
              hidesPages, score.selectionModel.selection == nil else { return }
        score.focusModel.lift(ScoreSelection(onset: ticks.lowerBound, end: ticks.upperBound, firstBar: bars.lowerBound, lastBar: bars.upperBound))
        score.focusModel.enter()
    }

    private func showLanes() {
        guard showsLanes else { return hideLanes() }
        if let place { falling.show(place) } else { falling.show(player.barBeats.whole, once: true) }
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

/// What the card of the place's notes large says to a screen reader (`FocusCardWords`): «Ноты крупно: такты 9–16»; the way
/// back is the window's ×, and no variation or version stands over the place in this stage.
struct PolkaLargeWords: FocusCardWords {
    let text: UIText
    let beats: BarBeats

    func cardLabel(_ place: FocusPlace?) -> String {
        text.format("polkaPiece.large.spoken", place?.passage.address(in: beats).words(text) ?? "")
    }

    var back: String { text["polkaLibrary.close"] }

    func ossiaLabel(variation name: String) -> String {
        name
    }

    func ossiaLabel(version name: String) -> String {
        name
    }
}
