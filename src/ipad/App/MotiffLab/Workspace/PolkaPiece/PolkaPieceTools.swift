import Combine
import Foundation

/// Stage 3's tools of one open piece, each the one owner of its state: the place's rhythm (PolkaRhythmModel),
/// the window «Падающие ноты» (PolkaFallingWindow) with the place's repeat in it (PolkaPlaceRepeat), how that rhythm is made (PolkaRhythmFindings), «Спрятать ноты» for the chosen place and what
/// ends it (PolkaHiddenNotes), the musician's takes of the place (PolkaTakes), «Аккорды по кругу» (PolkaChordRound),
/// the trace of the musician's work (PolkaWorkTrace), whether the panels round the notes are away (PolkaPanelsAway), the
/// piece's assistant (AssistantController), what its answers let hear (PolkaHeardAlone) and what it does by the
/// musician's words (PolkaAssistantActs). Made with the session (PolkaPieceSession), which holds no tool's state: this
/// makes them, wires them to the piece and to each other, and tells them what the screen does to all of them.
@MainActor
final class PolkaPieceTools {
    let rhythm: PolkaRhythmModel
    let window: PolkaFallingWindow
    /// «Повтор», held on while the window shows a place.
    let repeats: PolkaPlaceRepeat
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
    private let score: ScoreController
    private let player: Player
    /// The count before the notes and before a take, for the beats at the top (PolkaCountCover).
    var counting: PolkaCounting { PolkaCounting(notes: player.counting, take: takes.run.beats) }
    /// Whether a tool works in the chosen place: its notes are hidden, a take of it is made, its chords sound or the lanes show it.
    var workInPlace: Bool { hiding.hidden || takes.run.stage != .none || chords.on || window.open }
    /// One of these came to its end or began; notes opened after a try keep their place until the cursor moves, for «Спрятать снова».
    var workChanged: AnyPublisher<Void, Never> {
        hiding.closed.$span.map { _ in () }.merge(with: takes.run.$stage.map { _ in () }, chords.$on.map { _ in () }, window.$open.map { _ in () }).eraseToAnyPublisher()
    }
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player, text: UIText, consent: AssistantConsent) {
        self.score = score
        self.player = player
        rhythm = PolkaRhythmModel(piece: piece, score: score, player: player)
        window = PolkaFallingWindow(piece: piece, score: score, player: player, text: text)
        repeats = PolkaPlaceRepeat(window: window, player: player)
        findings = PolkaRhythmFindings(piece: piece, score: score, player: player)
        hiding = PolkaHiddenNotes(score: score, text: text)
        takes = PolkaTakes()
        chords = PolkaChordRound(piece: piece, score: score, player: player, text: text)
        trace = PolkaWorkTrace(piece: piece, score: score, player: player, text: text)
        assistant = AssistantController(consent: consent)
        answersSound = PolkaHeardAlone(player: player)
        PolkaPieceNames.follow(for: piece, language: text.language, shown: [
            score.reading.renamed, score.fingering.renamed, window.falling.roll.reload, hiding.renamed,
        ]).store(in: &following)
    }

    /// The tools wired to the `piece` they were made for. Once, from the session's `wire`, which gives what is its own: `cursorMoved` after
    /// the sound's cursor was dragged on the lanes, `stopNotes` and `playPlace` for a take (the notes' sound stops
    /// while one is recorded or heard; «Сравнить со звуком нот»). The hidden notes follow the place and sight-reading;
    /// the takes follow the place and stop when the notes play; the chords' round follows what sounds and leaves the
    /// notes while they are hidden; the trace follows the sound. The window is told to the session too (`opened`), and the
    /// page keys and pedals pressed in it (`stepPlace`, +1 or -1: behavior.md, 4.2.3). `goBack`: a finger touched a corner of the
    /// place left on the paper, which leaves the panels away; `eyeOpened`: a gesture in the notes opened the eye.
    func wire(to piece: OpenPiece, cursorMoved: @escaping @MainActor () -> Void, stopNotes: @escaping () -> Void,
              playPlace: @escaping () -> Void, opened: @escaping @MainActor () -> Void, stepPlace: @escaping @MainActor (Int) -> Void,
              goBack: @escaping @MainActor () -> Void, eyeOpened: @escaping @MainActor () -> Void) {
        rhythm.wire()
        window.wire(moved: cursorMoved)
        repeats.wire()
        findings.alone.wire()
        answersSound.wire()
        hiding.wire(piece: piece)
        takes.wire(piece: piece, score: score)
        takes.stopNotes = stopNotes
        takes.playPlace = playPlace
        takes.count = { [player] tick, beatsPerMinute in player.count(to: tick, beatsPerMinute: beatsPerMinute) }
        player.$state.removeDuplicates().filter { $0 == .playing }
            .sink { [weak self] _ in self?.takes.notesPlay() }.store(in: &following)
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
            switch touched {
            case .wayBack: goBack()
            case .eyeOpened: eyeOpened()
            default: self?.paperTouched()
            }
        }
        window.falling.roll.blankTapped = { [weak self] in
            // The touch gave the lanes the keyboard's keys: the notes' page takes them back, for Escape.
            self?.score.focusPage()
            self?.paperTouched()
        }
        // With the panels away no system is cut at the foot of the notes (BP-11); told again to a page that shows anew.
        panels.$away.removeDuplicates().combineLatest(score.$shown.removeDuplicates()).filter { $1 }
            .sink { [weak self] away, _ in Task { await self?.score.scorePage.send(.onlyWholeLines, ["on": away]) } }.store(in: &following)
        window.$open.removeDuplicates().sink { [panels, score, hiding] open in
            score.focusModel.placeKeys = open ? stepPlace : nil
            guard open else { return }
            opened()
            // The lanes hide no notes yet: hidden notes end as the lanes come (brief 4.9.1: it ends with a change of the view).
            hiding.end()
            panels.bringBack()
        }.store(in: &following)
    }

    /// The empty paper round the notes, in the window round the lanes, or round two places side by side, touched by a finger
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

    /// Another view covers the notes (a recording of the piece): the window over them goes, hidden notes show again (brief
    /// 4.9.1), a take stops and the trace is put away; the panels are back, for the way out. Closes the window, ends the
    /// hiding, the take's sound or recording and the trace's showing.
    func endForCover() {
        window.leave()
        hiding.end()
        answersSound.forget()
        findings.alone.forget()
        takes.leave()
        trace.show(false)
        panels.bringBack()
    }
}
