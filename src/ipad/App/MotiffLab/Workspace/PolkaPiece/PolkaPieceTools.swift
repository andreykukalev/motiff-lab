import Combine
import Foundation

/// Stage 3's tools of one open piece, each the one owner of its state: the place's rhythm and how it is made (PolkaRhythmModel),
/// the panel «Падающие ноты» (PolkaFallingWindow), «Спрятать ноты» for the chosen place and what
/// ends it (PolkaHiddenNotes), the musician's takes of the place (PolkaTakes), «Аккорды по кругу» (PolkaChordRound),
/// the trace of the musician's work (PolkaWorkTrace), whether the panels round the notes are away (PolkaPanelsAway), the
/// piece's assistant (AssistantController), what its answers let hear (PolkaHeardAlone) and what it does by the
/// musician's words (PolkaAssistantActs). Made with the session (PolkaPieceSession), which holds no tool's state: this
/// makes them, wires them to the piece and to each other, and tells them what the screen does to all of them.
@MainActor
final class PolkaPieceTools {
    let rhythm: PolkaRhythmModel
    let window: PolkaFallingWindow
    let hiding: PolkaHiddenNotes
    let takes: PolkaTakes
    let chords: PolkaChordRound
    let trace: PolkaWorkTrace
    let panels = PolkaPanelsAway()
    let assistant: AssistantController
    /// The places its question is about, in the notes.
    let askedInNotes = PolkaAskedInNotes()
    /// The answer's action that sounds («Сыграть 1–8», «Сыграть оба варианта»), by its place in the conversation.
    let answersSound: PolkaHeardAlone<String>
    let acts = PolkaAssistantActs()
    /// The piece's drafts, and the one open on its sheet.
    let drafts: PolkaDrafts
    private let score: ScoreController
    private let player: Player
    /// The count before the notes and before a take, for the beats on the shelf and at the sheet's foot (PolkaCountOverPlace, PolkaSheetBeats).
    var counting: PolkaCounting { PolkaCounting(notes: player.counting, take: takes.run.beats) }
    /// Whether a tool works in the chosen place: its notes are hidden, a take of it is made, its chords sound or the lanes show it.
    var workInPlace: Bool { hiding.hidden || takes.run.stage != .none || chords.on || window.open }
    /// One of these came to its end or began; notes opened after a try keep their place until the cursor moves, for hiding it again.
    var workChanged: AnyPublisher<Void, Never> {
        hiding.closed.$span.map { _ in () }.merge(with: takes.run.$stage.map { _ in () }, chords.$on.map { _ in () }, window.$open.map { _ in () }).eraseToAnyPublisher()
    }
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player, text: UIText, consent: AssistantConsent) {
        self.score = score
        self.player = player
        rhythm = PolkaRhythmModel(piece: piece, score: score, player: player)
        window = PolkaFallingWindow(piece: piece, score: score, player: player, text: text)
        hiding = PolkaHiddenNotes(score: score, text: text)
        takes = PolkaTakes()
        chords = PolkaChordRound(piece: piece, score: score, player: player, text: text)
        trace = PolkaWorkTrace(piece: piece, score: score, player: player, text: text)
        assistant = AssistantController(consent: consent, piece: piece.own?.id)
        answersSound = PolkaHeardAlone(player: player)
        drafts = PolkaDrafts(piece: piece, text: text)
        PolkaPieceNames.follow(for: piece, language: text.language, shown: [
            score.reading.renamed, score.fingering.renamed, window.falling.roll.reload, hiding.renamed,
        ]).store(in: &following)
    }

    /// The tools wired to the `piece` they were made for. Once, from the session's `wire`, which gives what is its own: `cursorMoved` after
    /// the sound's cursor was dragged on the lanes, `stopNotes` and `playNotes` for a take (the notes' sound stops
    /// while one is recorded or heard; «Сравнить со звуком нот»). The hidden notes follow the place and sight-reading;
    /// the takes follow the place and stop when the notes play; the chords' round follows what sounds and leaves the
    /// notes while they are hidden; the trace follows the sound. The window is told to the session too (`opened`), and the
    /// page keys and pedals pressed in it (`stepPlace`, +1 or -1: behavior.md, 4.2.3). `eyeOpened`: a gesture in the notes opened the eye.
    func wire(to piece: OpenPiece, cursorMoved: @escaping @MainActor () -> Void, stopNotes: @escaping () -> Void,
              playNotes: @escaping (_ tick: Double?) -> Void, opened: @escaping @MainActor () -> Void, stepPlace: @escaping @MainActor (Int) -> Void,
              eyeOpened: @escaping @MainActor () -> Void) {
        rhythm.wire()
        window.wire(moved: cursorMoved)
        answersSound.wire()
        score.notesChanged = { [weak self] in Task { await self?.reloadNotes(of: piece) } }
        hiding.wire(piece: piece)
        takes.wire(piece: piece, score: score)
        takes.stopNotes = stopNotes
        takes.playNotes = playNotes
        takes.open = { [player] in
            let tick = Int(player.tick.rounded())
            return PolkaTakes.Spot(span: tick..<tick)
        }
        takes.count = { [player] tick, beatsPerMinute in
            TakeSwitch.countIn.on ? player.count(to: tick, beatsPerMinute: beatsPerMinute) : nil
        }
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
            case let .standingTry(onset, back): self?.drafts.plateTouched(at: onset, back: back)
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
        askedInNotes.wire(assistant.desk, score)
        window.$open.removeDuplicates().sink { [panels, score, hiding] open in
            score.focusModel.placeKeys = open ? stepPlace : nil
            guard open else { return }
            opened()
            // The lanes hide no notes yet: hidden notes end as the lanes come (brief 4.9.1: it ends with a change of the view).
            hiding.end()
            panels.bringBack()
        }.store(in: &following)
    }

    /// What sounds and falls read again from music-core, once the notes of `piece` or its tempo are others; the sound goes on, the place and
    /// what goes round stay.
    func reloadNotes(of piece: OpenPiece) async {
        await player.reload(piece: piece.id)
        window.falling.roll.reload()
    }

    /// The empty paper round the notes, in the window round the lanes, or round two places side by side, touched by a finger
    /// (`PolkaPencil.paperTouched`).
    func paperTouched() {
        PolkaPencil.paperTouched(panels, by: score.stylus.hand,
                                 with: PolkaPencil.tool(boundary: score.phraseSigns.tool, taking: score.fingering.model.taking, drawing: score.penModel.drawing))
    }

    /// Another view covers the notes (a recording of the piece): the window over them goes, hidden notes show again (brief
    /// 4.9.1), a take stops and the trace is put away; the panels are back, for the way out. Closes the window, ends the
    /// hiding, the take's sound or recording and the trace's showing.
    func endForCover() {
        window.leave()
        hiding.end()
        answersSound.forget()
        rhythm.findings.alone.forget()
        takes.leave()
        trace.show(false)
        panels.bringBack()
    }
}
