import Combine
import Foundation

/// Stage 3's tools of one open piece, each the one owner of its state: «Крупно», the lanes and the place's rhythm
/// (PolkaRhythmModel), how that rhythm is made (PolkaRhythmFindings), «Спрятать ноты» for the chosen place and what
/// ends it (PolkaHiddenNotes), the musician's takes of the place (PolkaTakes), «Аккорды по кругу» (PolkaChordRound),
/// the trace of the musician's work (PolkaWorkTrace), whether the panels round the notes are away (PolkaPanelsAway), the
/// piece's assistant (AssistantController), what its answers let hear (PolkaHeardAlone) and what it does by the
/// musician's words (PolkaAssistantActs). Made with the session (PolkaPieceSession), which holds no tool's state: this
/// makes them, wires them to the piece and to each other, and tells them what the screen does to all of them.
@MainActor
final class PolkaPieceTools: PolkaOwnRepeat {
    let rhythm: PolkaRhythmModel
    let findings: PolkaRhythmFindings
    let hiding: PolkaHiddenNotes
    let takes: PolkaTakes
    let chords: PolkaChordRound
    let trace: PolkaWorkTrace
    let panels = PolkaPanelsAway()
    let assistant: AssistantController
    /// The answer's action that sounds («Сыграть 1–8», «Сыграть оба варианта»), by its place in the conversation.
    let answersSound: PolkaHeardAlone<String>
    let acts = PolkaAssistantActs()
    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    /// The count before the notes and before a take, for the beats at the top (PolkaCountCover).
    var counting: PolkaCounting { PolkaCounting(notes: player.counting, take: takes.run.beats) }
    /// «Повтор» held on while «Крупно» is open, and the musician's own to put back (PolkaLargeRepeat).
    private var largeRepeat = PolkaLargeRepeat()
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player, text: UIText, consent: AssistantConsent) {
        self.piece = piece
        self.score = score
        self.player = player
        rhythm = PolkaRhythmModel(piece: piece, score: score, player: player, text: text)
        findings = PolkaRhythmFindings(piece: piece, score: score, player: player)
        hiding = PolkaHiddenNotes(score: score, text: text)
        takes = PolkaTakes()
        chords = PolkaChordRound(piece: piece, score: score, player: player, text: text)
        trace = PolkaWorkTrace(piece: piece, score: score, player: player, text: text)
        assistant = AssistantController(consent: consent)
        answersSound = PolkaHeardAlone(player: player)
    }

    /// The tools wired to the piece. Once, from the session's `wire`, which gives what is its own: `cursorMoved` after
    /// the sound's cursor was dragged on the lanes, `stopNotes` and `playPlace` for a take (the notes' sound stops
    /// while one is recorded or heard; «Сравнить со звуком нот»). The hidden notes follow the place and sight-reading;
    /// the takes follow the place and stop when the notes play; the chords' round follows what sounds and leaves the
    /// notes while they are hidden; the trace follows the sound. «Крупно» is told to the session too (`large`: it
    /// opened), and the page keys and pedals pressed in it (`stepPlace`, +1 or -1: behavior.md, 4.2.3).
    /// `goBack`: a finger touched a corner of the place left on the paper, which leaves the panels away.
    func wire(cursorMoved: @escaping @MainActor () -> Void, stopNotes: @escaping () -> Void, playPlace: @escaping () -> Void,
              large: @escaping @MainActor () -> Void, stepPlace: @escaping @MainActor (Int) -> Void, goBack: @escaping @MainActor () -> Void) {
        rhythm.wire(moved: cursorMoved)
        findings.alone.wire()
        answersSound.wire()
        hiding.wire(piece: piece)
        takes.wire(piece: piece, score: score)
        takes.stopNotes = stopNotes
        takes.playPlace = playPlace
        takes.count = { [player] tick, beatsPerMinute in player.count(to: tick, beatsPerMinute: beatsPerMinute) }
        player.$state.removeDuplicates().filter { $0 == .playing }
            .sink { [weak self] _ in self?.takes.notesPlay() }.store(in: &following)
        // The lanes show the place's notes and the roll hides none yet: hidden notes end as the lanes come, and the top
        // bar says so (brief 4.9.1: it ends with a change of the view).
        rhythm.$open.combineLatest(rhythm.$large).map { $0 && $1 == .lanes }.removeDuplicates().filter { $0 }
            .sink { [weak self] _ in self?.hiding.end() }.store(in: &following)
        chords.wire()
        // Read on the next turn of the main queue, once the change it tells of is made.
        hiding.closed.objectWillChange.receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.chords.hideMarks(self.hiding.hidden)
            }
            .store(in: &following)
        trace.wire()
        score.paperTapped = { [weak self] touched in
            if case .wayBack = touched {
                // The palm beside the stylus goes nowhere.
                if self?.score.stylus.hand.rests == false { goBack() }
            } else {
                self?.paperTouched()
            }
        }
        rhythm.falling.roll.blankTapped = { [weak self] in
            // The touch gave the lanes the keyboard's keys: the notes' page takes them back, for Escape.
            self?.score.focusPage()
            self?.paperTouched()
        }
        // With the panels away no system is cut at the foot of the notes (BP-11); told again to a page that shows anew.
        panels.$away.removeDuplicates().combineLatest(score.$shown.removeDuplicates()).filter { $1 }
            .sink { [weak self] away, _ in Task { await self?.score.scorePage.send(.onlyWholeLines, ["on": away]) } }.store(in: &following)
        score.focusModel.placeKeys = stepPlace
        rhythm.$open.removeDuplicates().filter { $0 }.sink { [panels] _ in
            large()
            panels.bringBack()
        }.store(in: &following)
        // «Крупно» opened or closed, or «Повтор» pressed: looked at once the model and the player have their new values.
        rhythm.$open.removeDuplicates().combineLatest(player.$cycle.removeDuplicates())
            .sink { [weak self] _ in Task { [weak self] in self?.holdRepeat() } }.store(in: &following)
    }

    /// The empty paper round the notes, in «Крупно» round the lanes, or round two places side by side, touched by a finger
    /// (PolkaPanelsAway.paperTouched). None of the panels goes while the finger writes with a tool of the pencil, nor by the
    /// palm beside the stylus, and what the palm did just before the stylus came is put back (StylusHand).
    func paperTouched() {
        guard !score.stylus.hand.rests else { return }
        let tool = PolkaPencil.tool(boundary: score.phraseSigns.tool, taking: score.fingering.model.taking)
        guard panels.away || !PolkaPencil.takesPaper(tool, pencilOnly: InkInput.stylusPreferred) else { return }
        let away = panels.away
        panels.paperTouched()
        if panels.away != away { score.stylus.hand.did { [panels] in away ? panels.hide() : panels.bringBack() } }
    }

    var ownRepeat: Bool? { largeRepeat.before }

    /// Changes the player's repeat, or what it is again as «Крупно» closes.
    func takeRepeat(_ on: Bool) {
        if rhythm.open {
            largeRepeat.before = on
        } else if player.cycle != on {
            player.apply(.cycle)
        }
    }

    /// In «Крупно» the place always repeats (brief 4.4.10): «Повтор» goes on as it opens and stays on while it is
    /// open, and is the musician's own again as it closes. Changes the player's repeat.
    private func holdRepeat() {
        if largeRepeat.toggles(open: rhythm.open, cycle: player.cycle) { player.apply(.cycle) }
    }

    /// Another view covers the notes (a recording of the piece): hidden notes show again (brief 4.9.1), a take stops
    /// and the trace is put away; the panels are back, for the way out. Ends the hiding, the take's sound or recording
    /// and the trace's showing.
    func endForCover() {
        hiding.end()
        answersSound.forget()
        findings.alone.forget()
        takes.leave()
        trace.show(false)
        panels.bringBack()
    }
}
