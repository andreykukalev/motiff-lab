import Combine
import os
import SwiftUI

/// One open piece on the screen of the kit «Полка» (version 2.0, stage 1): its score (one `ScoreController` with its one
/// web view for as long as the piece is open, the kit's gesture table, `InputRules.Gestures.kit`) and its player, wired as
/// the playback model asks (a tap on the notes sets where the sound starts, the place is what plays, the sound's position
/// is drawn where the player is). The screen (PolkaPieceScreen) only draws what this holds and hands the musician's
/// actions in; its life (resume, saving) is in PolkaPieceLife.swift. Music-core and the engraving run off the main thread
/// in the models it calls.
@MainActor
final class PolkaPieceSession: ObservableObject {
    /// A notice above the shelf (kit, «Уведомление»): what changed; the place replaced or cleared has the way back.
    struct Notice: Equatable {
        var text: String
        var bringsBack = false
        var id = UUID()
    }

    let piece: OpenPiece
    let score: ScoreController
    let player: Player
    let text = UIText.current
    @Published private(set) var notice: Notice?
    /// The piece's stretch in view, in ticks, and the piece's end, for the strip; nil before the pages are drawn.
    @Published private(set) var inView: Range<Double>?
    @Published private(set) var pieceEnd: Double = 0
    /// Whether the sound plays and whether it could not load, as the shelf shows them (not every position report).
    @Published private(set) var playing = false
    @Published private(set) var soundFailed = false
    /// The player's state the shelf shows, read from it (the player reports its position 30 times a second, so the shelf
    /// does not observe it): the sound loaded, the place repeating, the hands heard and whether they can be heard apart.
    @Published private(set) var ready = false
    @Published private(set) var repeating = true
    @Published private(set) var hands = PlayerHands.both
    @Published private(set) var handsApart = false
    /// «±1 такт» sounding: the place with a bar before and after, once (PolkaPiecePlaying.swift).
    @Published var around = false
    /// The place «+ дальше» made, which shows the item chosen until the place changes (B-64).
    @Published var joined: ScoreSelection?
    /// The resume point this visit keeps (music-core's id), once read or saved (PolkaPieceLife.swift).
    var resumeId: String?
    /// The one run of «±1 такт» (the kept «Слушать подряд» with one place).
    let inTurn = PlacesInTurn()
    /// The ramp turned off by its switch, which needs no notice that it stopped.
    var rampTurnedOff = false
    var following: Set<AnyCancellable> = []
    /// Whether `wire` ran.
    var wired: Bool { !following.isEmpty }
    private var noticeEnds: Task<Void, Never>?
    private var turning: OSSignpostIntervalState?

    init(piece: OpenPiece) {
        ProbeCounts.shared.mark("screen")
        self.piece = piece
        score = ScoreController(mode: .select, gestures: .kit)
        player = Player()
    }

    /// The controllers' callbacks and what follows the player and the place. Once, as the screen appears.
    func wire() {
        score.placeTapped = { [weak self] beat in self?.placeTapped(beat) }
        score.playheadGestured = { [weak self] gesture in self?.player.handle(gesture) }
        player.$tick.sink { [weak self] tick in self?.playerMoved(tick) }.store(in: &following)
        player.$state.removeDuplicates().sink { [weak self] state in self?.playerStateChanged(to: state) }.store(in: &following)
        player.$soundFailed.removeDuplicates().assign(to: &$soundFailed)
        player.$ready.removeDuplicates().assign(to: &$ready)
        player.$cycle.removeDuplicates().assign(to: &$repeating)
        player.$hands.removeDuplicates().assign(to: &$hands)
        player.$handsHeld.map(\.canSeparate).removeDuplicates().assign(to: &$handsApart)
        player.$cycle.removeDuplicates().sink { [weak self] _ in self?.syncPlayheads() }.store(in: &following)
        score.focusModel.$playRange.removeDuplicates().sink { [weak self] range in self?.playRangeChanged(range) }.store(in: &following)
        score.selectionModel.$toast.compactMap { $0 }.sink { [weak self] toast in self?.placeLeft(toast) }.store(in: &following)
        // The join's mark goes with the place it made: any other place, the same bars chosen again included, has none.
        score.selectionModel.$selection.sink { [weak self] place in
            if let joined = self?.joined, place != joined { self?.joined = nil }
        }.store(in: &following)
        score.$pages.removeDuplicates().sink { [weak self] _ in self?.pagesMoved() }.store(in: &following)
        // The page tells its pages while it draws them, before a call can go to it: the view is read once they are drawn.
        score.$shown.removeDuplicates().filter { $0 }.sink { [weak self] _ in Task { await self?.readView() } }.store(in: &following)
        // A field over the screen let the keyboard go («Сведения о пьесе»): the page takes the page-turn keys and
        // pedals back, on the next turn of the main queue, when the field is no longer the one typed in.
        Typing.shared.$focus.map(\.editing).removeDuplicates().filter { !$0 }.receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.score.focusPage() }.store(in: &following)
        wirePlaying()
        wireReading()
    }

    // MARK: - The sound

    /// A tap on the notes: the sound's position goes to the beat tapped (kit rules, «Зоны касания и жесты»); no sound.
    private func placeTapped(_ beat: Range<Double>) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        player.apply(.place(beat.lowerBound))
    }

    /// Play or pause: the place, or the piece from the sound's position when nothing is chosen.
    func play() {
        if player.state == .stopped {
            let state = PolkaSpeed.begin(PolkaSpeed.playSound)
            player.$state.first { $0 == .playing }.sink { _ in PolkaSpeed.end(PolkaSpeed.playSound, state) }.store(in: &following)
        }
        player.apply(.press)
    }

    /// The sound's position a bar later or earlier (`by` bars), from the bar it is in: VoiceOver's way for a tap.
    func moveSound(by bars: Int) {
        let starts = player.barNumbers.map(\.start)
        guard let index = starts.lastIndex(where: { $0 <= player.tick }) ?? starts.indices.first else { return }
        let to = min(max(index + bars, 0), starts.count - 1)
        player.apply(.place(starts[to]))
    }

    /// The bar the sound's position is in chosen as the place: the button for the double tap.
    func chooseSoundBar() {
        guard let bar = player.barNumber(at: player.tick) else { return }
        score.selectBars(bar, bar, extend: false)
    }

    /// Once the sound has loaded: the beat lines the place snaps to, and the playback model as the page draws it.
    func applyModel() {
        score.setBeatLines(player.beatLines)
        score.setBarBeats(player.barBeats)
        pieceEnd = player.barBeats.marks.last?.at ?? 0
        syncPlayheads()
        if score.holdsSelection { player.hold(selection: score.focusModel.playRange?.range) }
    }

    private func playerMoved(_ tick: Double) {
        score.playhead(tick, playing: player.state == .playing)
    }

    /// A new Play follows the music again, even after the musician scrolled away.
    private func playerStateChanged(to state: TransportState) {
        playing = state == .playing
        score.playhead(player.tick, playing: state == .playing, follow: state == .playing)
        inTurn.followed(state: state, loop: player.loop, tick: player.tick)
    }

    /// The place changed: «±1 такт» under way ends and the model takes the new place.
    private func playRangeChanged(_ range: FocusModel.PlayRange?) {
        inTurn.stop()
        player.apply(.select(range?.range))
        syncPlayheads()
    }

    private func syncPlayheads() {
        let selection: Any = score.focusModel.playRange.map { PlayheadsShown.selection($0.range) as Any } ?? NSNull()
        score.showPlayheads(["selection": selection, "loop": player.cycle])
    }

    // MARK: - The place

    /// Bars `first`…`last` in words: «такты 10–13», «такт 3».
    func bars(_ first: Int, _ last: Int) -> String {
        first == last ? text.format("bars.one", String(first)) : text.format("bars.range", String(first), String(last))
    }

    /// The place's start or end a bar earlier or later (`by`), never past its other edge: the buttons for the handles.
    func moveEdge(start: Bool, by: Int) {
        guard let place = score.selectionModel.selection else { return }
        let first = start ? min(max(place.firstBar + by, 1), place.lastBar) : place.firstBar
        let last = start ? place.lastBar : max(min(place.lastBar + by, player.barBeats.lastBar ?? place.lastBar), place.firstBar)
        guard first != place.firstBar || last != place.lastBar else { return }
        score.selectBars(first, last, extend: false)
    }

    /// The place replaced or cleared: a notice with the way back, for the kit's time or until it is closed while VoiceOver
    /// runs (PolkaNotice.shownFor). SelectionModel shows its toast as it records the step, before the new place is stored,
    /// so the place stored now is the one before and the new one is read on the next turn of the main queue.
    private func placeLeft(_ toast: SelectionModel.Toast) {
        guard let before = score.selectionModel.selection else { return }
        DispatchQueue.main.async { [weak self] in self?.tellPlaceLeft(before, replaced: toast.replaced) }
    }

    private func tellPlaceLeft(_ before: ScoreSelection, replaced: Bool) {
        let old = bars(before.firstBar, before.lastBar)
        if replaced, let now = score.selectionModel.selection {
            show(Notice(text: text.format("polkaPiece.replaced", bars(now.firstBar, now.lastBar), old), bringsBack: true))
        } else {
            show(Notice(text: text.format("polkaPiece.cleared", old), bringsBack: true))
        }
    }

    /// «Вернуть прежнее»: the place before comes back.
    func bringBack() {
        notice = nil
        score.undoSelection()
    }

    /// A notice above the shelf for the kit's time (or until closed while VoiceOver runs), and VoiceOver told it.
    func show(_ shown: Notice) {
        notice = shown
        noticeEnds?.cancel()
        noticeEnds = shown.announce { [weak self] in
            if self?.notice?.id == shown.id { self?.notice = nil }
        }
    }

    func closeNotice() {
        notice = nil
    }

    // MARK: - The pages

    /// A page turned from the screen (the buttons, VoiceOver, the strip's ends): `by` views on.
    func turn(_ by: Int) {
        turning = PolkaSpeed.begin(PolkaSpeed.pageTurn)
        score.turn(by)
    }

    /// The pages in view changed: the strip's frame follows and a turn under way has its answer.
    private func pagesMoved() {
        if let turning {
            PolkaSpeed.end(PolkaSpeed.pageTurn, turning)
            self.turning = nil
        }
        Task { [weak self] in await self?.readView() }
    }

    /// The piece's stretch in view, from the first tick of the first page shown to that of the page after the last.
    func readView() async {
        let pages = score.pages
        guard pages.count > 0, let start = await score.firstTick(onPage: pages.first) else { return }
        let end = pages.last < pages.count ? await score.firstTick(onPage: pages.last + 1) : nil
        inView = start..<max(end ?? pieceEnd, start + 1)
    }

    /// The pages in view: the strip's frame goes there.
    func show(tick: Double) {
        Task { await score.reveal(tick) }
    }
}

extension PolkaPieceSession.Notice {
    /// Posts the notice to VoiceOver as a piece screen shows it, the notes' or the recording's, and starts the wait of
    /// the kit's time for it, after which `over` is called for the screen to take it off. Returns that wait, nil when
    /// the notice stays until it is closed (`PolkaNotice.shownFor`).
    @MainActor
    func announce(thenExpireOver over: @escaping @MainActor () -> Void) -> Task<Void, Never>? {
        UIAccessibility.post(notification: .announcement, argument: text)
        guard let seconds = PolkaNotice.shownFor else { return nil }
        return Task {
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            over()
        }
    }
}
