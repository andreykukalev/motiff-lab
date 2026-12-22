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
    let piece: OpenPiece
    let score: ScoreController
    let player: Player
    let text: UIText
    /// The whole-piece strip, thin or open (PolkaStripModel): told here what closes it and what keeps it open.
    let strip = PolkaStripModel()
    /// The piece's labels of приёмы, the walk along a label and a sign's menu (PolkaPieceLabels.swift).
    let labels: PolkaPieceLabelsModel
    /// The starts of the phrases in notes as pictures, for the rows of «Фразы» (PolkaExcerptImages): made once each,
    /// drawn by the score's page.
    let excerpts: PolkaExcerptImages
    /// «Спрятать ноты» for the chosen place and what ends it (PolkaHiddenNotes), and the musician's takes of the place
    /// (PolkaTakes): stage 3's tools, each the one owner of its state.
    let hiding: PolkaHiddenNotes
    let takes: PolkaTakes
    @Published private(set) var notice: PolkaSessionNotice?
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
    /// «Такт до места» on: each lap sounds the bar before the place too (brief 4.4.3; PolkaPiecePlaying.swift). This
    /// session's alone: off as every piece opens, never kept (Andrei's answer 4 of 17.12).
    @Published private(set) var leadBar = false
    /// Where the notes last went by a touch of the open strip (`jump`), for the phrase it offers to choose there
    /// (PolkaPhraseCue); nil before any.
    @Published private(set) var jumpedTo: Double?
    /// The first-open line of the pencil shows (canvas B-01; PolkaPencilHint): once for a piece, until closed.
    @Published private(set) var pencilHint = false
    /// The piece has opened (`appeared`): from now a place that is an own phrase is kept as the one to go on from
    /// (`rememberPlace`, PolkaPiecePhrases.swift).
    var remembersPlaces = false
    /// «Добавить такт» asked music-core and has not had its answer: a second press waits for it (PolkaPiecePlaying.swift).
    var addingBar = false
    /// The resume point this visit keeps (music-core's id), once read or saved (PolkaPieceLife.swift).
    var resumeId: String?
    /// The ramp turned off by its switch, which needs no notice that it stopped.
    var rampTurnedOff = false
    var following: Set<AnyCancellable> = []
    /// Whether `wire` ran.
    var wired: Bool { !following.isEmpty }
    /// How long the notice stays; the screen tells it when the notice's (i) is opened or closed.
    let noticeWait = PolkaNoticeWait()
    /// «Вернуть» after a new place: the cursor it puts back with the place before, as the next change of the place
    /// arrives (`playRangeChanged`).
    private var returning: Double?
    /// The last tap on the notes: the cursor before it moved it, the beat tapped and when (`cursorBefore`).
    private var lastTap: TapMove?
    private var turning: OSSignpostIntervalState?

    init(piece: OpenPiece, catalogue: LabelCatalogue? = nil) {
        ProbeCounts.shared.mark("screen")
        self.piece = piece
        labels = PolkaPieceLabelsModel(catalogue: catalogue)
        let text = UIText.current
        self.text = text
        let score = ScoreController(mode: .select, gestures: .kit)
        self.score = score
        excerpts = PolkaExcerptImages(page: score.scorePage)
        player = Player()
        hiding = PolkaHiddenNotes(score: score, text: text)
        takes = PolkaTakes()
        #if DEBUG
        ScreensProbe.sound = { [weak player = self.player] in
            player.map { (player: Player) -> String in
                let sounds = player.selection.map { "\(Int($0.lowerBound))-\(Int($0.upperBound))" } ?? "none"
                return " tick=\(Int(player.tick)) loop=\(player.cycle ? 1 : 0) playing=\(player.state == .playing ? 1 : 0) sounds=\(sounds)"
            } ?? ""
        }
        #endif
    }

    /// The controllers' callbacks and what follows the player and the place. Once, as the screen appears.
    func wire() {
        score.placeTapped = { [weak self] beat in self?.placeTapped(beat) }
        score.playheadGestured = { [weak self] gesture in
            self?.player.handle(gesture)
            self?.syncPlayheads()
        }
        score.concertLeft = { [weak self] in self?.endSightReading() }
        score.playPressed = { [weak self] in self?.play() }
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
        score.$pages.removeDuplicates().sink { [weak self] _ in self?.pagesMoved() }.store(in: &following)
        // The open strip stays with «Вернуться к курсору» while a jump from it has the cursor out of sight (answer 6 of 21.12).
        score.$playheadAway.map { $0 != nil }.removeDuplicates().sink { [weak self] away in self?.strip.take(.cursor(away: away)) }
            .store(in: &following)
        // The page tells its pages while it draws them, before a call can go to it: the view is read once they are drawn.
        score.$shown.removeDuplicates().filter { $0 }.sink { [weak self] _ in Task { await self?.readView() } }.store(in: &following)
        // A field over the screen let the keyboard go («Сведения о пьесе»): the page takes the page-turn keys and
        // pedals back, on the next turn of the main queue, when the field is no longer the one typed in.
        Typing.shared.$focus.map(\.editing).removeDuplicates().filter { !$0 }.receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.score.focusPage() }.store(in: &following)
        wirePlaying()
        wireReading()
        wirePhrases()
        wireLabels()
        wireTools()
    }

    // MARK: - The sound

    /// A tap on the notes: the sound's position goes to the beat tapped (kit rules, «Зоны касания и жесты»); no sound.
    /// Kept as the first tap of a double tap it may be (`lastTap`).
    private func placeTapped(_ beat: Range<Double>) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        lastTap = TapMove(from: player.tick, beat: beat, at: .now)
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
        chooseBar(bar)
    }

    /// A bar chosen as the place, as a double tap on it chooses it: a new place in place of the one there was (17.12).
    func chooseBar(_ bar: Int) {
        Task { await score.select(request: ScoreController.barsRequest(bar, bar), replaces: true) }
    }

    /// Once the sound has loaded: the beat lines the place snaps to, and the playback model as the page draws it.
    func applyModel() {
        score.setBeatLines(player.beatLines)
        score.setBarBeats(player.barBeats)
        pieceEnd = player.barBeats.marks.last?.at ?? 0
        if score.holdsSelection { player.hold(selection: whatSounds) }
        syncPlayheads()
    }

    private func playerMoved(_ tick: Double) {
        score.playhead(tick, playing: player.state == .playing)
    }

    /// A new Play follows the music again, even after the musician scrolled away.
    private func playerStateChanged(to state: TransportState) {
        playing = state == .playing
        if playing { strip.take(.play) }
        score.playhead(player.tick, playing: state == .playing, follow: state == .playing)
    }

    /// The place changed: the model takes what sounds now (`sounding`), with how the musician changed the place, for where
    /// the one cursor goes (17.12); a new place is told with the way back. A notice whose way back takes back another
    /// place than this one goes (`Notice.made`).
    private func playRangeChanged(_ range: FocusModel.PlayRange?) {
        if let made = notice?.made, range?.range != made { notice = nil }
        strip.take(.chose)
        let kind = score.selectionModel.changed
        let change = returning.map(PlaybackModel.PlaceChange.back) ?? Self.placeChange(kind)
        returning = nil
        let before = player.tick
        let after = player.apply(.select(sounding(range?.range), change))
        syncPlayheads()
        if change == .new, let place = score.selectionModel.selection, kind == .replace || after.tick != before {
            tellNewPlace(place, cursor: Self.cursorBefore(place.onset..<place.end, standing: before, tap: lastTap, now: .now))
        }
        if change != .kept { lastTap = nil }
        labelMenuFollows(pagesMoved: false)
        rememberPlace()
    }

    /// A tap on the notes that moved the cursor: from where, to which beat, when.
    struct TapMove {
        let from: Double
        let beat: Range<Double>
        let at: ContinuousClock.Instant
    }

    /// How long after a tap a new place holding its beat still counts as the double tap it began: the page pairs taps
    /// 320 ms apart (selection-places.ts, DOUBLE_TAP_MS), and its answer comes back through music-core.
    nonisolated static let doubleTapAnswer: Duration = .seconds(1)

    /// Where the cursor stood before the musician made the new place `place`, for «Вернуть»: a double tap's first
    /// tap moves the cursor (the page's, kit «Зоны касания и жесты»), so when the new place holds that tap's beat and came
    /// within `doubleTapAnswer`, the cursor from before the tap; else where it stood as the place changed (`standing`).
    nonisolated static func cursorBefore(_ place: Range<Double>, standing: Double, tap: TapMove?,
                                         now: ContinuousClock.Instant) -> Double {
        guard let tap, now - tap.at <= doubleTapAnswer, place.contains(tap.beat.lowerBound) else { return standing }
        return tap.from
    }

    /// How a step of the place's history moves the one cursor (17.12, kit «Курсор звука, место и что звучит», brief 6.8.4
    /// item 6): a place made or chosen in place of another is new, an edge moved keeps it inside; a change that is no
    /// step of the musician's (the resume point, Undo) and a clear follow the model's older rule.
    nonisolated static func placeChange(_ kind: SelectionHistory<SelectionSpan>.Step.Kind?) -> PlaybackModel.PlaceChange {
        switch kind {
        case .create?, .replace?:
            return .new
        case .change?:
            return .edge
        case .clear?, nil:
            return .kept
        }
    }

    /// The page's cursor (17.12): what sounds, as the model has taken it (the place's play range is still the one before
    /// while its change is told), whether it loops, the bar before the place while it sounds (`lead`) and the cursor's
    /// words while it is held (C-06). The page only draws them; a held cursor's are sent again as it is dragged (`wire`).
    func syncPlayheads() {
        let selection: Any = player.selection.map { PlayheadsShown.selection($0) as Any } ?? NSNull()
        let lead = PlayheadsShown.lead(sounds: player.selection, placeStart: score.selectionModel.selection?.onset)
        let leadShown: Any = lead.map { PlayheadsShown.selection($0).merging(["label": text["polkaPiece.leadBar.mark"]]) { $1 } as Any } ?? NSNull()
        score.showPlayheads(["selection": selection, "loop": player.cycle, "lead": leadShown, "words": heldWords.map { $0 as Any } ?? NSNull()])
    }

    /// The words beside the cursor while it is held (kit «Курсор звука, место и что звучит», C-06): «такт 11 · проходимые
    /// ноты звучат», at the bar it was last dragged to; nil while it is not held.
    private var heldWords: String? {
        guard let held = player.drag, let bar = player.barNumber(at: held.last) else { return nil }
        return text.format("polkaPiece.sound.held", bars(bar, bar))
    }

    // MARK: - The place

    /// Bars `first`…`last` in words: «такты 10–13», «такт 3», «затакт» (`barsText`).
    func bars(_ first: Int, _ last: Int) -> String {
        barsText(first, last, text)
    }

    /// From bar `bar` in words, for what sounds: «с такта 9», «с затакта».
    func fromBar(_ bar: Int) -> String {
        bar == 0 ? text["polkaPiece.fromPickup"] : text.format("polkaPiece.fromBar", String(bar))
    }

    /// The place's start or end a bar earlier or later (`by`), never past its other edge: the buttons for the handles.
    func moveEdge(start: Bool, by: Int) {
        guard let place = score.selectionModel.selection else { return }
        let first = start ? min(max(place.firstBar + by, 1), place.lastBar) : place.firstBar
        let last = start ? place.lastBar : max(min(place.lastBar + by, player.barBeats.lastBar ?? place.lastBar), place.firstBar)
        guard first != place.firstBar || last != place.lastBar else { return }
        score.selectBars(first, last, extend: false)
    }

    /// The place cleared: a notice with the way back, for the kit's time or until it is closed while VoiceOver runs
    /// (PolkaNotice.shownFor). A place replaced is a new place, told as the model has taken it (`tellNewPlace`).
    private func placeLeft(_ toast: SelectionModel.Toast) {
        guard !toast.replaced, let before = score.selectionModel.selection else { return }
        show(PolkaSessionNotice(text: text.format("polkaPiece.cleared", bars(before.firstBar, before.lastBar)), bringsBack: true))
    }

    /// A new place (C-03): where it is and that the cursor is at the start of what sounds, playing on from there if it
    /// played, with the way back to the place before and the cursor where it stood (`cursor`).
    private func tellNewPlace(_ place: ScoreSelection, cursor: Double) {
        show(PolkaSessionNotice(text: text.format("polkaPiece.newPlace", bars(place.firstBar, place.lastBar)),
                                detail: newPlaceDetail(place), bringsBack: true, cursor: cursor, made: place.onset..<place.end))
    }

    /// What the new place's notice explains, as the model has taken it: «Курсор в его начале…»; where what sounds starts
    /// before the place («Такт до места» on), the cursor is there, and the words say so: «Звучит с такта 4. Курсор в
    /// начале…» (E-leadbar-4).
    func newPlaceDetail(_ place: ScoreSelection) -> String {
        let playing = player.state == .playing
        guard let sounds = player.selection, sounds.lowerBound < place.onset, let lead = player.barBeats.at(sounds.lowerBound) else {
            return text[playing ? "polkaPiece.newPlace.more" : "polkaPiece.newPlace.more.stopped"]
        }
        return text.format(playing ? "polkaPiece.newPlace.more.lead" : "polkaPiece.newPlace.more.lead.stopped", fromBar(lead.bar))
    }

    /// «Вернуть»: the place before comes back, and after a new place the cursor where it stood, playing on if it
    /// played (the lead's decision of 17.12).
    func bringBack() {
        bringPlaceBack(cursor: notice?.cursor)
    }

    /// The place before comes back, and the cursor to `cursor`, where it stood (the notice's, or the one a label's
    /// walk kept for the strip's «Вернуть прежнее»). Changes the place, the cursor and the notice.
    func bringPlaceBack(cursor: Double?) {
        returning = score.selectionModel.steps.canUndo ? cursor : nil
        notice = nil
        score.undoSelection()
    }

    /// A notice above the shelf for the kit's time (or until closed while VoiceOver runs), and VoiceOver told it.
    func show(_ shown: PolkaSessionNotice) {
        notice = shown
        noticeWait.begin(shown) { [weak self] in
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
        labelMenuFollows(pagesMoved: true)
        Task { [weak self] in await self?.readView() }
    }

    /// The piece's stretch in view, from the first tick of the first page shown to that of the page after the last. Pages
    /// that moved while it was read leave it to the read they started: a view changed in «Ещё» passes the pages by on its
    /// way, and that read's answer, coming last, put the strip's frame over the first page (B2 of the 1.22 screen check).
    func readView() async {
        let pages = score.pages
        guard pages.count > 0, let start = await score.firstTick(onPage: pages.first) else { return }
        let end = pages.last < pages.count ? await score.firstTick(onPage: pages.last + 1) : nil
        guard score.pages == pages else { return }
        inView = start..<max(end ?? pieceEnd, start + 1)
    }

    /// A touch of the open strip's track: the notes go there, and the strip stays open while that leaves the cursor
    /// out of sight. Scrolls the notes and tells the strip; the cursor and the place stay.
    func jump(to tick: Double) {
        if jumpedTo != tick { jumpedTo = tick }
        strip.take(.jumped(cursorAway: score.playheadAway != nil))
        Task { await score.reveal(tick) }
    }

    /// The pencil's first-open line shown where the piece has no phrases, has not shown it and the line is not over
    /// for every piece (`PolkaPencilHint.shows`), and kept as shown on this iPad, so it never shows for the piece
    /// again; a piece that opens with own phrases ends the line for every piece, as a boundary set does. Once, as the
    /// piece opens. Here beside `pencilHint`, its one writer.
    func offerPencilHint(in defaults: UserDefaults = .standard) {
        guard let phrases = score.selectionModel.phrases else { return }
        guard phrases.units.isEmpty else {
            ViewStates.keepPencilHintOver(in: defaults)
            return
        }
        guard let id = piece.own?.id,
              PolkaPencilHint.shows(phrases: phrases, seen: ViewStates.pencilHintSeen(id, in: defaults),
                                    over: ViewStates.pencilHintOver(in: defaults)) else { return }
        ViewStates.keepPencilHintSeen(id, in: defaults)
        pencilHint = true
    }

    /// The pencil's line put away as the pencil is taken: for this piece, where it has shown.
    func closePencilHint() {
        if pencilHint { pencilHint = false }
    }

    /// The pencil's line over for every piece on this iPad, and put away here: by its ×, or as the musician sets an
    /// own boundary (kit rules of 22.12, Andrei's answer 7). Writes the device's setting `ViewStates.pencilHintOver`.
    func endPencilHint(in defaults: UserDefaults = .standard) {
        ViewStates.keepPencilHintOver(in: defaults)
        closePencilHint()
    }

    /// «Такт до места» on or off (brief 4.4.3): the place stays as it is and what sounds gains or loses the bar before it;
    /// the cursor follows as for an edge moved, kept where it is inside what sounds, else at its start, playing on
    /// (E-leadbar-2). Changes the player's loop and position. Here beside `leadBar`, its one writer.
    func toggleLeadBar() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        leadBar.toggle()
        player.apply(.select(whatSounds, .edge))
        syncPlayheads()
    }
}
