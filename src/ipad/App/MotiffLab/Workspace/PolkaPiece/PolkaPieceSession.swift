import Combine
import os
import SwiftUI

/// One open piece on the screen of the kit «Полка» (version 2.0, stage 1): its score (one `ScoreController` with its one
/// web view for as long as the piece is open, the kit's gesture table, `InputRules`) and its player, wired as
/// the playback model asks (a tap on the notes sets where the sound starts, the place is what plays, the sound's position
/// is drawn where the player is). The screen (PolkaPieceScreen) only draws what this holds and hands the musician's
/// actions in; its life (resume, saving) is in PolkaPieceLife.swift. Music-core and the engraving run off the main thread
/// in the models it calls.
@MainActor
final class PolkaPieceSession: ObservableObject, PolkaPhrasesHost, PolkaLabelsHost, PolkaAsLeftHost, PolkaPlayNowHost {
    let piece: OpenPiece
    let score: ScoreController
    let player: Player
    let text: UIText
    /// The notes led by the piece's map and by the strip at their right edge, and the eye of the top bar.
    let sheet: PolkaPieceSheet
    /// The piece's labels of приёмы, the walk along a label and a sign's menu (PolkaPieceLabelsModel): the one owner
    /// of its state.
    let labels: PolkaPieceLabelsModel
    /// The musician's phrases on the screen (PolkaPiecePhrases): their edits told, the
    /// pencil's lens and its first-open line; the one owner of its state.
    let phrases: PolkaPiecePhrases
    /// Stage 3's tools, each the one owner of its state: the panel «Падающие ноты» and the rhythm, hidden notes, takes, the chords'
    /// round, the work's trace, the assistant (PolkaPieceTools).
    let tools: PolkaPieceTools
    /// The notice on the piece's line and how long it stays (PolkaTold), the one owner of both; the notices' view observes it.
    let told = PolkaTold()
    /// The notice shown now.
    var notice: PolkaSessionNotice? { told.notice }
    /// The piece's end, for the map; 0 before the sound's beats are read.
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
    /// The piece opened as it was left, and «Место не выбрано» (PolkaPieceOffers): what the shelf and the notices offer of them.
    let offers: PolkaPieceOffers
    /// The ramp turned off by its switch, which needs no notice that it stopped.
    var rampTurnedOff = false
    var following: Set<AnyCancellable> = []
    /// Whether `wire` ran.
    var wired: Bool { !following.isEmpty }
    /// The way back to the place left (PolkaWayBack), and where the cursor stood before a tap on the notes.
    let wayBack: PolkaWayBack
    private var turning: OSSignpostIntervalState?

    /// `consent`: the app's one consent to the assistant; its own where no library is behind the screen.
    init(piece: OpenPiece, catalogue: LabelCatalogue? = nil, consent: AssistantConsent? = nil) {
        ProbeCounts.shared.mark("screen")
        self.piece = piece
        let text = UIText.current
        self.text = text
        let score = ScoreController(mode: .select)
        self.score = score
        let player = Player()
        self.player = player
        sheet = PolkaPieceSheet(score: score)
        phrases = PolkaPiecePhrases(piece: piece, score: score, player: player, text: text)
        offers = PolkaPieceOffers(piece: piece, score: score, player: player, atCursor: phrases.atCursor, text: text)
        labels = PolkaPieceLabelsModel(piece: piece, score: score, player: player, text: text, catalogue: catalogue)
        tools = PolkaPieceTools(piece: piece, score: score, player: player, text: text, consent: consent ?? AssistantConsent())
        wayBack = PolkaWayBack(score: score, player: player)
        phrases.host = self
        labels.host = self
        score.rest.opens(with: FirstSheets.shared.take(piece), project: piece.own?.id)
        probe()
    }

    /// The UI tests' probe reads this piece from here on: as its screen is made, and as it comes back from behind another. Changes `ScreensProbe`.
    func probe() {
        #if DEBUG
        // Other notes over the piece's have a session of their own for a while: the probe stays with the piece's.
        if !piece.shownOnly {
            if score.piece != nil { ScreensProbe.score = score }
            ScreensProbe.sound = { [weak player = self.player, weak panels = tools.panels] in
                player.map { (player: Player) -> String in
                    let sounds = player.selection.map { "\(Int($0.lowerBound))-\(Int($0.upperBound))" } ?? "none"
                    return " tick=\(Int(player.tick)) loop=\(player.cycle ? 1 : 0) playing=\(player.state == .playing ? 1 : 0) sounds=\(sounds)"
                        + " panels=\(panels?.away == true ? 0 : 1)"
                } ?? ""
            }
        }
        #endif
    }

    /// The controllers' callbacks and what follows the player and the place. Once, as the screen appears.
    func wire() {
        PieceFileKeeper.shared.keep(piece, with: score.stylus)
        PieceFileKeeper.shared.keep(piece, with: offers.asLeft.point)
        PieceFileKeeper.shared.keep(piece, with: score.marksModel.desk)
        score.marksModel.desk.tell = { [told, text] in told.show(PolkaSessionNotice.of($0, text)) }
        score.placeTapped = { [weak self] beat in self?.placeTapped(beat) }
        score.playheadGestured = { [weak self] gesture in self.map { PolkaPalm($0).leads(gesture) } }
        score.stylus.palm.cursorStands = { [weak self] place in self.map { PolkaPalm($0).cursorStands(before: place) } ?? { _ in } }
        score.leaving = { [weak self] in self?.leaving }
        score.notesChanged = { [weak self] in
            Task { await self?.reloadNotes() }
        }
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
        score.selectionModel.$toast.compactMap { $0 }.sink { [weak self] _ in self?.placeLeft() }.store(in: &following)
        score.$pages.removeDuplicates().sink { [weak self] _ in self?.pagesMoved() }.store(in: &following)
        // A field over the screen let the keyboard go («Сведения о пьесе»): the page takes the page-turn keys and
        // pedals back, on the next turn of the main queue, when the field is no longer the one typed in.
        Typing.shared.$focus.map(\.editing).removeDuplicates().filter { !$0 }.receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.score.focusPage() }.store(in: &following)
        PolkaPencil(self).wire()
        wirePlaying()
        wireReading()
        phrases.wire(told: told)
        labels.wire()
        offers.wire(host: self, tools: tools, told: told)
        tools.drafts.wire(self)
        offers.line.sounding = { [weak self] in self?.sounding($0) ?? $0 }
        wayBack.leadBar = { [weak self] in self?.leadBar == true }
        following.formUnion(PolkaAwayTold.following(told, tools: tools, player: player, text: text))
        tools.takes.tell = { [told, text] in told.show(PolkaTakes.removed($0, text)) }
        tools.wire(to: piece, cursorMoved: { [weak self] in self?.syncPlayheads() }, stopNotes: { [weak self] in self?.stopSound() },
                   playNotes: { [weak self] in self?.playPlaceFromStart(from: $0) },
                   // The pencil's lens has the notes to itself: it goes as the window opens.
                   opened: { [weak self] in self.map { PolkaPencil($0).putAway() } },
                   stepPlace: { [weak self] by in self?.phrases.arrows.go(after: by > 0) },
                   eyeOpened: { [weak self] in self?.sheet.eye.open() })
        sheet.eye.wire(score: score, tools: tools)
        // The neighbouring own phrase arrives with its notes hidden while the notes are (brief 4.9.5).
        phrases.arrows.choosing = { [weak self] on in
            self.map { $0.tools.hiding.carries = on && $0.tools.hiding.closed.span != nil }
        }
    }

    // MARK: - The sound

    /// What sounds and falls read again from music-core, once the piece's notes or its tempo are others; the sound goes on, the place and
    /// what goes round stay.
    func reloadNotes() async {
        await player.reload(piece: piece.id)
        tools.window.falling.roll.reload()
    }

    /// A tap on the notes: the sound's position goes to the beat tapped (kit rules, «Зоны касания и жесты»); no sound.
    /// Kept as the first tap of a double tap it may be (`PolkaCursorReturn.tapped`). While the trace of the work shows,
    /// the tap also opens the card of the stretch tapped (PolkaWorkTrace). The palm's beside the stylus does nothing (StylusHand).
    private func placeTapped(_ beat: Range<Double>) {
        guard !score.stylus.hand.rests else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        if !sheet.eye.on { tools.trace.touched(at: beat.lowerBound) }
        let stood = player.tick
        wayBack.cursor.tapped(from: stood, beat: beat, at: .now)
        player.apply(.place(beat.lowerBound))
        score.stylus.hand.did { [weak self] in self?.player.apply(.place(stood)) }
    }

    /// Play or pause: the place, or the piece from the sound's position when nothing is chosen.
    func play() {
        // Play shows Stop while a take is counted: a touch lets the count go, and nothing sounds or records.
        if tools.takes.counting { return tools.takes.toggleRecording() }
        if player.state == .stopped {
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
        tools.window.beatsRead()
        pieceEnd = player.barBeats.bars.last?.end ?? 0
        player.hold(selection: whatSounds)
        syncPlayheads()
    }

    private func playerMoved(_ tick: Double) {
        score.playhead(tick, playing: player.state == .playing)
    }

    /// A new Play follows the music again, even after the musician scrolled away.
    private func playerStateChanged(to state: TransportState) {
        playing = state == .playing
        if playing { offers.asLeft.ends() }
        score.playhead(player.tick, playing: state == .playing, follow: state == .playing)
    }

    /// The place changed: the model takes what sounds now (`sounding`), with how the musician changed the place, for where
    /// the one cursor goes (17.12). A new place is said to VoiceOver alone, since the shelf shows it and the way back
    /// (kit behaviour, «Сообщения»); an edge moved leaves the place before for that way back (`edgeMoved`). A notice whose way
    /// back takes back another place than this one goes (`Notice.made`).
    private func playRangeChanged(_ range: FocusModel.PlayRange?) {
        if let made = notice?.made, range?.range != made { told.close() }
        offers.asLeft.ends()
        let chosen = score.selectionModel.selection
        let back = wayBack.arrives(at: chosen)
        if let back { leadBar = back.leadBar }
        let change = (back?.cursor ?? wayBack.cursor.takeReturning()).map(PlaybackModel.PlaceChange.back)
            ?? Self.placeChange(score.selectionModel.changed)
        if change == .edge, !addingBar { edgeMoved() }
        let before = player.tick
        let after = player.apply(.select(sounding(range?.range), change))
        wayBack.cursor.placed(from: before, to: after.tick)
        syncPlayheads()
        if let back { wayBack.bring(back) }
        if let place = chosen, change == .new || back != nil {
            if change == .new { wayBack.chose(place.onset..<place.end) }
            say(placeWords.chosen(address(of: place)))
        }
        if change != .kept { wayBack.cursor.forgetTap() }
        labels.menuFollows(pagesMoved: false)
    }

    /// The musician led an edge of the place, before the player follows («+1 после места» tells its own, `tellAdded`): the way back leads to
    /// the place as it was, and where the panels and the shelf with it are away the notice has that way (BP-08); else VoiceOver alone is told.
    private func edgeMoved() {
        guard let step = score.selectionModel.steps.done.last, let place = score.selectionModel.selection,
              let moved = placeWords.moved(step, to: place, beats: player.barBeats) else { return }
        wayBack.left(by: step)
        if !tools.panels.away { return say(moved.spoken ?? moved.text) }
        if notice?.made != place.onset..<place.end { show(moved) }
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
        guard let place = score.selectionModel.selection, let edges = PolkaPlaceEdge.moved(place, start: start, by: by, beats: player.barBeats) else { return }
        Task { await score.select(edges.lowerBound, edges.upperBound) }
    }

    /// The musician takes the place off or puts another in its stead, before the player follows: the way back has it
    /// (PolkaWayBack), and VoiceOver is told of a place taken off.
    private func placeLeft() {
        guard let step = score.selectionModel.steps.done.last else { return }
        wayBack.left(by: step)
        if step.after == nil, let before = score.selectionModel.selection { say(placeWords.cleared(address(of: before))) }
    }

    /// What VoiceOver alone is told, since the screen shows it where it changed.
    private func say(_ words: String) {
        UIAccessibility.post(notification: .announcement, argument: words)
    }

    /// The way back of an edge moved or a bar added: the place before comes back, and the cursor to `cursor` where one is given (the
    /// assistant's). Changes the place, the cursor and the notice.
    func bringPlaceBack(cursor: Double? = nil) {
        wayBack.cursor.bringBack(to: score.selectionModel.steps.canUndo ? cursor : nil)
        told.close()
        wayBack.undoesLastStep()
        score.undoSelection()
    }

    /// A notice on the piece's line for the kit's time (or until another while VoiceOver runs), and VoiceOver told it.
    func show(_ shown: PolkaSessionNotice) {
        told.show(shown)
    }

    func closeNotice() {
        told.close()
    }

    // MARK: - The pages

    /// A page turned from the screen (the buttons, VoiceOver, the map's step): `by` views on.
    func turn(_ by: Int) {
        turning = PolkaSpeed.begin(PolkaSpeed.pageTurn)
        score.turn(by)
    }

    /// The view with `page` brought by the shelf's arrow; the cursor and the place stay.
    func turn(toPage page: Int) {
        turning = PolkaSpeed.begin(PolkaSpeed.pageTurn)
        score.showPage(page)
    }

    /// The pages in view changed: a turn under way has its answer.
    private func pagesMoved() {
        if let turning {
            PolkaSpeed.end(PolkaSpeed.pageTurn, turning)
            self.turning = nil
        }
        labels.menuFollows(pagesMoved: true)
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
