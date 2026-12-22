import Combine
import SwiftUI

/// «Крупно», the lanes and the rhythm of the chosen place (2.0 stage 3; brief 4.4.9–4.4.14; canvas B-08, B-41, B-42,
/// B-43): the place alone and large, as notes or as lanes on the keyboard, the lanes as the two hands' rhythm, the place
/// sounding as its rhythm alone, and the count over its notes. It owns what the musician chose of these and tells the
/// kept layer: «Крупно» is the focus model's (`FocusModel.focused`, which `open` only reads), the lanes are the roll's
/// one web view, made with the piece's session so that it is loaded before it is asked for, the rhythm alone is the
/// player's (`Player.rhythm`, read as `alone`), and the count is drawn by the notes' page over the engraving. What the
/// lanes and the count show, and how the place's rhythm is made, is music-core's (`rhythm.hands`, `rhythm.count`,
/// `rhythm.place`), read off the main thread. All of it is the
/// place's: with no place nothing here is on, and none is kept when the piece closes except «Крупно» itself, at the
/// resume point.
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
    /// How the chosen place's rhythm is made, as music-core read it (`readFacts`); nil until it is read for this place.
    @Published private(set) var facts: RhythmPlaceAnswer?
    /// The finding of `facts` whose bars sound as their rhythm alone now (`hear`), by its start; nil while none does.
    @Published private(set) var hearing: Double?
    let roll = RollController()
    /// The dark theme, as the screen tells it: the roll draws in it.
    var dark = false {
        didSet { if dark != oldValue, prepared { roll.show(piece, dark: dark) } }
    }

    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    private let text: UIText
    private var prepared = false
    /// The place `facts` was read for.
    private var factsOf: Range<Double>?
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player, text: UIText) {
        self.piece = piece
        self.score = score
        self.player = player
        self.text = text
    }

    /// Follows the focus, the place and the player, and takes what the musician does on the lanes: `moved` is told
    /// after the sound's cursor was dragged there, for the notes' page to draw it. Once, with the session's own wiring.
    func wire(moved: @escaping @MainActor () -> Void) {
        score.focusModel.words = PolkaLargeWords(text: text)
        score.focusModel.$focused.removeDuplicates().sink { [weak self] focused in self?.focusChanged(focused) }.store(in: &following)
        score.focusModel.$playRange.map { $0?.range }.removeDuplicates().sink { [weak self] place in self?.placeChanged(place) }
            .store(in: &following)
        player.$rhythm.removeDuplicates().assign(to: &$alone)
        player.$tick.sink { [weak self] tick in self?.playerMoved(tick) }.store(in: &following)
        player.$state.removeDuplicates().sink { [weak self] state in
            self?.tellPosition(playing: state == .playing)
            // A finding's bars ended or were stopped: after the player has its new state, the place's sound comes back.
            if state == .stopped { Task { [weak self] in self?.endHearing(stopped: true) } }
        }.store(in: &following)
        // Another owner took the player's loop (a new place, the repeat): the finding sounds no more.
        player.$hearingAlone.removeDuplicates().sink { [weak self] alone in
            if !alone { Task { [weak self] in self?.endHearing(stopped: false) } }
        }.store(in: &following)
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
        guard on != player.rhythm, !on || score.selectionModel.selection != nil else { return }
        player.rhythm = on
    }

    /// «Счёт над нотами» on or off: the page draws music-core's count over the place, or takes it away.
    func count(_ on: Bool) {
        guard on != counting, !on || score.selectionModel.selection != nil else { return }
        counting = on
        Task { await sendCount() }
    }

    /// Reads how the chosen place's rhythm is made («Как устроен ритм этого места»), off the main thread; what was
    /// read for another place goes at once, and with no place there is none.
    func readFacts() async {
        let place = score.selectionModel.selection.map { $0.onset..<$0.end }
        if place != factsOf { facts = nil }
        factsOf = place
        guard place != nil else { return }
        let read = await PieceCore(piece: piece.id).rhythmPlace().value
        guard factsOf == place else { return }
        facts = read
    }

    /// «Показать в нотах» (brief 4.6.9: from every finding the way to the notes): the pages go to where a finding of the
    /// place's rhythm is. The place stays as it is.
    func showInNotes(_ tick: Double) {
        Task { await score.reveal(tick) }
    }

    /// «Услышать ритм» of a finding (brief 4.6.9 with 4.4.12): the whole bars that hold `span` sound once as their rhythm
    /// alone, of the hand chosen, and stop at their end; pressed again while they sound, it stops them. They sound in the
    /// piece's place (`Player.hearAlone`), so the place and its repeat are as they were once they end (`endHearing`).
    /// Starts the sound.
    func hear(_ span: RhythmSpan) {
        if hearing == span.onset {
            player.stopAlone()
            return
        }
        let bars = Self.wholeBars(span.onset..<span.end, beats: player.barBeats)
        let request = Player.notesRequest(hands: player.hands, guitar: nil, voices: player.voices, semitones: player.semitones, rhythm: true)
        Task {
            guard let sound = await PieceCore(piece: piece.id).playback(request).value.map(PlaybackScore.init) else { return }
            let notes = sound.notes.filter { bars.contains($0.onset) }
            guard !notes.isEmpty else { return }
            hearing = span.onset
            player.hearAlone(notes, over: bars)
        }
    }

    /// The whole bars that hold a stretch, as the player's beats have them; the stretch itself where they do not.
    nonisolated static func wholeBars(_ span: Range<Double>, beats: BarBeats) -> Range<Double> {
        guard let first = beats.at(span.lowerBound)?.bar, let last = beats.at(max(span.lowerBound, span.upperBound - 1))?.bar,
              first <= last, let whole = beats.span(bars: first...last) else { return span }
        return whole
    }

    /// A finding's bars sound no more: they ended or were stopped (`stopped`), or another loop took their place. The
    /// engine loops what the playback model says again, which brings the piece's own sound back (`Player.applyLoop`).
    private func endHearing(stopped: Bool) {
        guard hearing != nil, stopped ? player.state == .stopped : !player.hearingAlone else { return }
        hearing = nil
        player.perform([PlaybackModel.engineLoop(player.model).map { TransportStep.loop($0) } ?? .loopOff])
    }

    // MARK: - What it follows

    private func focusChanged(_ focused: Bool) {
        open = focused
        if focused { showLarge() } else { hideLanes() }
    }

    /// The place changed: the count and the lanes are of the new one; with no place, what was the place's goes.
    private func placeChanged(_ place: Range<Double>?) {
        guard let place else {
            if player.rhythm { player.rhythm = false }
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
            roll.showRhythm(hands, labels: [
                "right": text["polkaPiece.lanes.right"], "left": text["polkaPiece.lanes.left"], "aria": text["polkaPiece.lanes.strip"],
            ])
        }
    }

    private func hideLanes() {
        roll.place = nil
        roll.bind(nil)
        roll.showRhythm(nil)
        handsInferred = false
    }

    private func sendCount() async {
        let on = counting
        var marks: RhythmCountAnswer?
        if on { marks = await PieceCore(piece: piece.id).rhythmCount().value }
        guard on == counting else { return }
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
