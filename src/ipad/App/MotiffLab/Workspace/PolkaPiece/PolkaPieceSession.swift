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
final class PolkaPieceSession: ObservableObject, PolkaPhrasesHost, PolkaLabelsHost, PolkaAsLeftHost {
    let piece: OpenPiece
    let score: ScoreController
    let player: Player
    let text: UIText
    /// The whole-piece strip, thin or open (PolkaStripModel): told here what closes it and what keeps it open.
    let strip: PolkaStripModel
    /// The piece's labels of приёмы, the walk along a label and a sign's menu (PolkaPieceLabelsModel): the one owner
    /// of its state.
    let labels: PolkaPieceLabelsModel
    /// The musician's phrases on the screen (PolkaPiecePhrases): what the strip offers of them, their edits told, the
    /// pencil's lens and its first-open line; the one owner of its state.
    let phrases: PolkaPiecePhrases
    /// Stage 3's tools, each the one owner of its state: «Крупно» and the rhythm, hidden notes, takes, the chords'
    /// round, the work's trace, the assistant (PolkaPieceTools).
    let tools: PolkaPieceTools
    /// The notice above the shelf and how long it stays (PolkaTold), the one owner of both; the notices' view observes it.
    let told = PolkaTold()
    /// The notice shown now.
    var notice: PolkaSessionNotice? { told.notice }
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
    /// «+1 перед местом» on: each lap sounds the bar before the place too (brief 4.4.3; PolkaPiecePlaying.swift). This
    /// session's alone: off as every piece opens, never kept (Andrei's answer 4 of 17.12).
    @Published private(set) var leadBar = false
    /// «+1 после места» asked music-core and has not had its answer: a second press waits for it (PolkaPiecePlaying.swift).
    var addingBar = false
    /// The piece opened as it was left, and «Место не выбрано» (PolkaStripOffers): what the strip offers of them.
    let offers: PolkaStripOffers
    /// Over the piece's PDF with no place chosen, the start of the first page in view, for what is looked at to sound
    /// (PolkaPdfSound); nil: from the cursor.
    var playsFrom: () -> Double? = { nil }
    /// The ramp turned off by its switch, which needs no notice that it stopped.
    var rampTurnedOff = false
    var following: Set<AnyCancellable> = []
    /// Whether `wire` ran.
    var wired: Bool { !following.isEmpty }
    /// The cursor «Вернуть» puts back after a new place, and the last tap on the notes it may go back before
    /// (PolkaCursorReturn).
    private var cursorReturn = PolkaCursorReturn()
    private var turning: OSSignpostIntervalState?

    /// `consent`: the app's one consent to the assistant; its own where no library is behind the screen.
    init(piece: OpenPiece, catalogue: LabelCatalogue? = nil, consent: AssistantConsent? = nil) {
        ProbeCounts.shared.mark("screen")
        self.piece = piece
        let text = UIText.current
        self.text = text
        let score = ScoreController(mode: .select, gestures: .kit)
        self.score = score
        let player = Player()
        self.player = player
        let strip = PolkaStripModel()
        self.strip = strip
        phrases = PolkaPiecePhrases(piece: piece, score: score, player: player, strip: strip, text: text)
        offers = PolkaStripOffers(piece: piece, score: score, player: player, strip: strip, atCursor: phrases.atCursor, text: text)
        labels = PolkaPieceLabelsModel(piece: piece, score: score, player: player, strip: strip, text: text, catalogue: catalogue)
        tools = PolkaPieceTools(piece: piece, score: score, player: player, text: text, consent: consent ?? AssistantConsent())
        phrases.host = self
        labels.host = self
        #if DEBUG
        ScreensProbe.sound = { [weak player = self.player, weak panels = tools.panels] in
            player.map { (player: Player) -> String in
                let sounds = player.selection.map { "\(Int($0.lowerBound))-\(Int($0.upperBound))" } ?? "none"
                return " tick=\(Int(player.tick)) loop=\(player.cycle ? 1 : 0) playing=\(player.state == .playing ? 1 : 0) sounds=\(sounds)"
                    + " panels=\(panels?.away == true ? 0 : 1)"
            } ?? ""
        }
        #endif
    }

    /// The controllers' callbacks and what follows the player and the place. Once, as the screen appears.
    func wire() {
        PieceFileKeeper.shared.keep(piece, with: offers.asLeft.point)
        score.placeTapped = { [weak self] beat in self?.placeTapped(beat) }
        score.playheadGestured = { [weak self] gesture in
            self?.player.handle(gesture)
            self?.syncPlayheads()
        }
        score.leaving = { [weak self] in self?.leaving }
        score.playPressed = { [weak self] in self?.play() }
        player.$tick.sink { [weak self] tick in self?.playerMoved(tick) }.store(in: &following)
        player.$state.removeDuplicates().sink { [weak self] state in self?.playerStateChanged(to: state) }.store(in: &following)
        player.$soundFailed.removeDuplicates().assign(to: &$soundFailed)
        player.$ready.removeDuplicates().assign(to: &$ready)
        player.$cycle.removeDuplicates().assign(to: &$repeating)
        player.$sound.map(\.hands).removeDuplicates().assign(to: &$hands)
        player.$handsHeld.map(\.canSeparate).removeDuplicates().assign(to: &$handsApart)
        player.$cycle.removeDuplicates().sink { [weak self] _ in self?.syncPlayheads() }.store(in: &following)
        score.focusModel.$playRange.removeDuplicates().sink { [weak self] range in self?.playRangeChanged(range) }.store(in: &following)
        score.selectionModel.$toast.compactMap { $0 }.sink { [weak self] toast in self?.placeLeft(toast) }.store(in: &following)
        score.$pages.removeDuplicates().sink { [weak self] _ in self?.pagesMoved() }.store(in: &following)
        // The open strip stays with «Вернуться к курсору» while a jump from it has the cursor out of sight (answer 6 of 21.12).
        score.$playheadAway.map { $0 != nil }.removeDuplicates().sink { [weak self] away in
            if !away { self?.phrases.jumped(to: nil) }
            self?.strip.take(.cursor(away: away))
        }.store(in: &following)
        // The page tells its pages while it draws them, before a call can go to it: the view is read once they are drawn.
        score.$shown.removeDuplicates().filter { $0 }.sink { [weak self] _ in Task { await self?.readView() } }.store(in: &following)
        // A field over the screen let the keyboard go («Сведения о пьесе»): the page takes the page-turn keys and
        // pedals back, on the next turn of the main queue, when the field is no longer the one typed in.
        Typing.shared.$focus.map(\.editing).removeDuplicates().filter { !$0 }.receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.score.focusPage() }.store(in: &following)
        score.fingering.kept = { [weak self] in
            self.map { $0.show(PolkaSessionNotice(text: $0.text["polkaPiece.fingers.kept"], offer: .undoKeptFingers)) }
        }
        wirePlaying()
        wireReading()
        phrases.wire()
        labels.wire()
        offers.wire(host: self, repeats: tools)
        following.formUnion(PolkaAwayTold.following(told, tools: tools, player: player, text: text))
        tools.wire(cursorMoved: { [weak self] in self?.syncPlayheads() }, stopNotes: { [weak self] in self?.stopSound() },
                   playPlace: { [weak self] in self?.playPlaceFromStart() },
                   // «Крупно» takes no pencil (brief 4.4.10): its lens goes as «Крупно» opens.
                   large: { [weak self] in self.map { PolkaPencil($0).putAway() } },
                   stepPlace: { [weak self] by in self?.phrases.arrows.go(after: by > 0) })
        // The neighbouring own phrase arrives with its notes hidden while the notes are (brief 4.9.5).
        phrases.arrows.choosing = { [weak self] on in
            self.map { $0.tools.hiding.carries = on && $0.tools.hiding.closed.span != nil }
        }
    }

    // MARK: - The sound

    /// A tap on the notes: the sound's position goes to the beat tapped (kit rules, «Зоны касания и жесты»); no sound.
    /// Kept as the first tap of a double tap it may be (`PolkaCursorReturn.tapped`). While the trace of the work shows,
    /// the tap also opens the card of the stretch tapped (PolkaWorkTrace).
    private func placeTapped(_ beat: Range<Double>) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        tools.trace.touched(at: beat.lowerBound)
        cursorReturn.tapped(from: player.tick, beat: beat, at: .now)
        player.apply(.place(beat.lowerBound))
    }

    /// Play or pause: the place, or the piece from the sound's position when nothing is chosen (`playsFrom`).
    func play() { press(from: playsFrom) }

    /// Play from the sound's position whatever is in view: a sound that was stopped goes on where it was.
    func playOn() { press { nil } }

    /// Play or pause, a start taken from `start` when it gives one.
    private func press(from start: () -> Double?) {
        // Play shows Stop while a take is counted: a touch lets the count go, and nothing sounds or records.
        if tools.takes.counting { return tools.takes.toggleRecording() }
        if player.state == .stopped {
            if let start = start() { player.apply(.place(start)) }
            let state = PolkaSpeed.begin(PolkaSpeed.playSound)
            player.$state.first { $0 == .playing }.sink { _ in PolkaSpeed.end(PolkaSpeed.playSound, state) }.store(in: &following)
        }
        player.apply(.press)
    }

    /// The sound's position a bar later or earlier (`by` bars), from the bar it is in: VoiceOver's way for a tap.
    func moveSound(by bars: Int, inPlace: Bool = false) {
        let starts = player.barNumbers.map(\.start)
        guard let index = starts.lastIndex(where: { $0 <= player.tick }) ?? starts.indices.first else { return }
        let to = min(max(index + bars, 0), starts.count - 1)
        player.apply(inPlace ? .seekInLoop(starts[to]) : .place(starts[to]))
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
        score.phraseSigns.setBarBeats(player.barBeats)
        tools.rhythm.nameBars(by: player.barBeats)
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
        if playing {
            offers.asLeft.played()
            strip.take(.play)
        }
        score.playhead(player.tick, playing: state == .playing, follow: state == .playing)
    }

    /// The place changed: the model takes what sounds now (`sounding`), with how the musician changed the place, for where
    /// the one cursor goes (17.12); a new place and an edge moved are told with the way back, but «+1 после места», which
    /// tells its own (`tellAdded`). A notice whose way back takes back another
    /// place than this one goes (`Notice.made`). A place chosen closes the strip; one the strip's «Вернуть прежнее» brings
    /// back does not (`PolkaPieceAsLeft.takesBack`), nor a place cleared.
    private func playRangeChanged(_ range: FocusModel.PlayRange?) {
        if let made = notice?.made, range?.range != made { told.close() }
        let returns = offers.asLeft.takesBack(range?.range)
        if range != nil, !returns { strip.take(.chose) }
        let kind = score.selectionModel.changed
        let change = cursorReturn.takeReturning().map(PlaybackModel.PlaceChange.back) ?? Self.placeChange(kind)
        let before = player.tick
        let after = player.apply(.select(sounding(range?.range), change))
        syncPlayheads()
        if change == .new, let place = score.selectionModel.selection, kind == .replace || after.tick != before {
            tellNewPlace(place, cursor: cursorReturn.before(place.onset..<place.end, standing: before, now: .now))
        }
        if change == .edge, !addingBar, let place = score.selectionModel.selection, notice?.made != place.onset..<place.end,
           let moved = placeWords.moved(score.selectionModel.steps.done.last, to: place, beats: player.barBeats) { show(moved) }
        if change != .kept { cursorReturn.forgetTap() }
        labels.menuFollows(pagesMoved: false)
        if returns { offers.asLeft.returned() }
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

    /// The words beside the cursor while it is held (kit «Курсор звука, место и что звучит», C-06): «11.1 · проходимые
    /// ноты звучат», at the beat it was last dragged to; nil while it is not held.
    private var heldWords: String? {
        guard let held = player.drag, let at = player.barBeats.at(held.last) else { return nil }
        return text.format("polkaPiece.sound.held", at.text)
    }

    // MARK: - The place

    /// The notices of a place.
    var placeWords: PolkaPlaceWords { PolkaPlaceWords(text: text) }

    /// The place's address, as the piece's beats stand now.
    func address(of place: ScoreSelection) -> BarSpan {
        place.address(in: player.barBeats)
    }

    /// The place's start or end a bar earlier or later (`by`), never past its other edge, which stays where it is: the
    /// buttons for the handles.
    func moveEdge(start: Bool, by: Int) {
        guard let place = score.selectionModel.selection, let edges = Self.moved(place, start: start, by: by, beats: player.barBeats) else { return }
        Task { await score.select(edges.lowerBound, edges.upperBound) }
    }

    /// The `place` with its start at the start of the bar `by` from the one it starts in, or its end at the end of the one
    /// `by` from the one it ends in (E-edge-4); in the piece's first (last) bar, out to that bar's own start (end), as
    /// «+1 после места» goes. nil where the edge has nowhere to go.
    nonisolated static func moved(_ place: ScoreSelection, start: Bool, by: Int, beats: BarBeats) -> Range<Double>? {
        let own = start ? place.firstBar : place.lastBar
        let outermost = start ? by < 0 && own == beats.bars.first?.number : by > 0 && own == beats.bars.last?.number
        let bar = outermost ? own : own + by
        guard start ? bar <= place.lastBar : bar >= place.firstBar, let whole = beats.span(bars: bar...bar) else { return nil }
        let moved = start ? whole.lowerBound..<place.end : place.onset..<whole.upperBound
        return moved == place.onset..<place.end ? nil : moved
    }

    /// The place cleared: a notice with the way back, for the kit's time or until it is closed while VoiceOver runs
    /// (PolkaNotice.shownFor); none for «С начала пьесы», whose way back is the strip's. A place replaced
    /// is a new place, told as the model has taken it (`tellNewPlace`).
    private func placeLeft(_ toast: SelectionModel.Toast) {
        guard !toast.replaced, !offers.asLeft.clearing, let before = score.selectionModel.selection else { return }
        show(placeWords.cleared(address(of: before)))
    }

    /// A new place (C-03), told as the model has taken it (PolkaPlaceWords: where it is, what sounds where that starts
    /// before the place, that the cursor is at its start), with the way back to the place before and the cursor where
    /// it stood (`cursor`).
    private func tellNewPlace(_ place: ScoreSelection, cursor: Double) {
        let sounds = player.selection.flatMap { $0.lowerBound < place.onset ? player.barBeats.address(of: $0) : nil }
        var told = placeWords.newPlace(address(of: place), sounds: sounds, playing: player.state == .playing)
        told.cursor = cursor
        told.made = place.onset..<place.end
        show(told)
    }

    /// «Вернуть»: the place before comes back, and after a new place the cursor where it stood, playing on if it
    /// played (the lead's decision of 17.12).
    func bringBack() {
        bringPlaceBack(cursor: notice?.cursor)
    }

    /// The place before comes back, and the cursor to `cursor`, where it stood (the notice's, or the one a label's
    /// walk kept for the strip's «Вернуть прежнее»). Changes the place, the cursor and the notice.
    func bringPlaceBack(cursor: Double?) {
        cursorReturn.bringBack(to: score.selectionModel.steps.canUndo ? cursor : nil)
        told.close()
        score.undoSelection()
    }

    /// A notice above the shelf for the kit's time (or until closed while VoiceOver runs), and VoiceOver told it.
    func show(_ shown: PolkaSessionNotice) {
        told.show(shown)
    }

    func closeNotice() {
        told.close()
    }

    func closeNotice(offering offer: PolkaSessionNotice.Offer) {
        if told.notice?.offer == offer { told.close() }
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
        labels.menuFollows(pagesMoved: true)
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
        phrases.jumped(to: tick)
        strip.take(.jumped(cursorAway: score.playheadAway != nil))
        Task { await score.reveal(tick) }
    }

    /// «+1 перед местом» on or off (brief 4.4.3): the place stays as it is and what sounds gains or loses the bar before it;
    /// the cursor follows as for an edge moved, kept where it is inside what sounds, else at its start, playing on
    /// (E-leadbar-2), and a ramp goes on. Changes the player's loop and position. Here beside `leadBar`, its one writer.
    func toggleLeadBar() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        leadBar.toggle()
        player.resound(whatSounds)
        syncPlayheads()
    }
}
