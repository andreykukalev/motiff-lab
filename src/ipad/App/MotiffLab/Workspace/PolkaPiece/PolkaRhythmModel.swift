import Combine
import SwiftUI

/// «Крупно», the lanes and the rhythm of the chosen place (2.0 stage 3; brief 4.4.9–4.4.14; canvas B-08, B-41, B-42,
/// B-43): the place alone and large, as notes or as lanes on the keyboard, the lanes as the two hands' rhythm, the place
/// sounding as its rhythm alone, and the count over its notes. It owns what the musician chose of these and tells the
/// kept layer: «Крупно» is the focus model's (`FocusModel.focused`, which `open` only reads), the lanes are the roll's
/// one web view, made with the piece's session so that it is loaded before it is asked for, the rhythm alone is the
/// player's (`PlayerSound.rhythm`, read as `alone`), and the count is drawn by the notes' page over the engraving. What
/// the lanes and the count show is music-core's (`rhythm.hands`, `rhythm.count`), read off the main thread; how the
/// place's rhythm is made is PolkaRhythmFindings'. All of it is the place's: with no place nothing here is on, and none
/// is kept when the piece closes except «Крупно» itself, at the resume point.
@MainActor
final class PolkaRhythmModel: ObservableObject {
    /// What «Крупно» shows: the place's notes, or its lanes.
    enum Large: Hashable {
        case notes, lanes
    }

    /// What the lanes show: the notes over the keyboard's keys, or the rhythm of the two hands.
    enum Lanes: Hashable {
        case keyboard, hands
    }

    /// Whether «Крупно» is open, as the focus model has it.
    @Published private(set) var open = false
    @Published private(set) var large = Large.notes
    @Published private(set) var lanes = Lanes.keyboard
    /// «Ритм без высоты» on, as the player has it.
    @Published private(set) var alone = false
    /// «Счёт над нотами» on.
    @Published private(set) var counting = false
    /// Whether the hands of the rhythm shown were worked out by the app, which the lanes then say.
    @Published private(set) var handsInferred = false
    let roll: RollController
    /// The two hands' rhythm in the roll's place, told to the roll's page again on each load.
    private let strip: RollRhythmStrip
    /// The dark theme, as the screen tells it: the roll draws in it.
    var dark = false {
        didSet { if dark != oldValue, prepared { roll.show(piece, dark: dark) } }
    }

    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    private let text: UIText
    private var prepared = false
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player, text: UIText) {
        self.piece = piece
        self.score = score
        self.player = player
        self.text = text
        let roll = RollController()
        self.roll = roll
        strip = RollRhythmStrip(roll: roll)
    }

    /// Follows the focus, the place and the player, and takes what the musician does on the lanes: `moved` is told
    /// after the sound's cursor was dragged there, for the notes' page to draw it. Once, with the session's own wiring.
    func wire(moved: @escaping @MainActor () -> Void) {
        score.focusModel.words = PolkaLargeWords(text: text)
        score.focusModel.$focused.removeDuplicates().sink { [weak self] focused in self?.focusChanged(focused) }.store(in: &following)
        score.focusModel.$playRange.map { $0?.range }.removeDuplicates().sink { [weak self] place in self?.placeChanged(place) }
            .store(in: &following)
        player.$sound.map(\.rhythm).removeDuplicates().assign(to: &$alone)
        player.$tick.sink { [weak self] tick in self?.playerMoved(tick) }.store(in: &following)
        player.$state.removeDuplicates().sink { [weak self] state in self?.tellPosition(playing: state == .playing) }
            .store(in: &following)
        roll.playheadMoved = { [weak self] tick, _ in _ = self?.player.apply(.place(tick)) }
        roll.playheadGestured = { [weak self] gesture in
            self?.player.handle(gesture)
            moved()
        }
        roll.spacePressed = { [weak self] in _ = self?.player.apply(.press) }
    }

    /// The roll's notes loaded before the lanes are asked for, once the piece's own notes are on the screen.
    func prepare() {
        prepared = true
        roll.show(piece, dark: dark)
    }

    // MARK: - What the musician chooses

    /// «Крупно» for the chosen place, as its notes or its lanes; nothing without a place.
    func enter(_ large: Large) {
        self.large = large
        score.focusModel.showAsRoll(large == .lanes)
        if open { showLarge() } else { score.focusModel.enter() }
    }

    /// «К нотам»: back to the pages, the place as it is.
    func leave() {
        score.focusModel.leave()
    }

    /// «Полосы на клавиатуре» or «Ритм двух рук одной полосой»: «Крупно» with the lanes showing that.
    func enterLanes(_ lanes: Lanes) {
        self.lanes = lanes
        enter(.lanes)
    }

    /// «Ритм без высоты» on or off: the player sounds the rhythm alone, at once.
    func soundAlone(_ on: Bool) {
        guard on != player.sound.rhythm, !on || score.selectionModel.selection != nil else { return }
        player.sound.rhythm = on
    }

    /// «Счёт над нотами» on or off: the page draws music-core's count over the place, or takes it away.
    func count(_ on: Bool) {
        guard on != counting, !on || score.selectionModel.selection != nil else { return }
        counting = on
        Task { await sendCount() }
    }

    // MARK: - What it follows

    private func focusChanged(_ focused: Bool) {
        open = focused
        if focused { showLarge() } else { hideLanes() }
    }

    /// The place changed: the count and the lanes are of the new one; with no place, what was the place's goes.
    private func placeChanged(_ place: Range<Double>?) {
        guard let place else {
            if player.sound.rhythm { player.sound.rhythm = false }
            counting = false
            hideLanes()
            Task { await sendCount() }
            return
        }
        if counting { Task { await sendCount() } }
        if open { showLarge(place) }
    }

    private func playerMoved(_ tick: Double) {
        guard open, large == .lanes else { return }
        roll.position(tick, playing: player.state == .playing)
    }

    private func tellPosition(playing: Bool) {
        guard open, large == .lanes else { return }
        roll.position(player.tick, playing: playing)
    }

    /// «Крупно» as chosen now: the lanes over the card, bound to the place (`given` while its change is being told, when
    /// the focus model still holds the one before), or the card alone.
    private func showLarge(_ given: Range<Double>? = nil) {
        guard large == .lanes, let place = given ?? score.focusModel.playRange?.range else {
            hideLanes()
            return
        }
        if !prepared { prepare() }
        roll.bind(place)
        roll.place = .focus
        roll.position(player.tick, playing: player.state == .playing)
        let shown = lanes
        Task {
            var hands: RhythmHandsAnswer?
            if shown == .hands { hands = await PieceCore(piece: piece.id).rhythmHands().value }
            // Another place or another choice while music-core answered: the newer call shows its own.
            guard open, large == .lanes, lanes == shown, score.focusModel.playRange?.range == place else { return }
            // The keyboard's lanes are coloured by hand too: whether the piece's hands were worked out is the player's.
            handsInferred = hands?.inferred ?? player.handsHeld.inferred
            strip.show(hands, labels: [
                "right": text["polkaPiece.lanes.right"], "left": text["polkaPiece.lanes.left"], "aria": text["polkaPiece.lanes.strip"],
            ])
        }
    }

    private func hideLanes() {
        roll.place = nil
        roll.bind(nil)
        strip.show(nil)
        handsInferred = false
    }

    /// What a count would be asked for now.
    private var countAsk: PolkaCountAsk {
        PolkaCountAsk(on: counting, place: score.selectionModel.selection.map { $0.onset..<$0.end })
    }

    private func sendCount() async {
        let asked = countAsk
        var marks: RhythmCountAnswer?
        if asked.on { marks = await PieceCore(piece: piece.id).rhythmCount().value }
        // The count turned off or another place chosen while music-core answered: the newer call draws its own.
        guard asked == countAsk else { return }
        await score.scorePage.send(.count, marks?.argument ?? ["marks": [Any]()])
    }
}

/// What the card of «Крупно» says to a screen reader (`FocusCardWords`): «Крупно: такты 9–16»; the way back is the top
/// bar's «К нотам», and no variation or version stands over the place in this stage.
struct PolkaLargeWords: FocusCardWords {
    let text: UIText

    func cardLabel(_ place: FocusPlace?) -> String {
        text.format("polkaPiece.large.spoken", place.map { barsText($0.firstBar, $0.lastBar, text) } ?? "")
    }

    func back(to entry: ExpandEntry) -> String {
        text["polkaPiece.large.back"]
    }

    func ossiaLabel(variation name: String) -> String {
        name
    }

    func ossiaLabel(version name: String) -> String {
        name
    }
}
