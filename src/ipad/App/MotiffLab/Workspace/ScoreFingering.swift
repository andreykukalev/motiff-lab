import Combine
import Foundation

/// The fingering on the score (ADR 0039; canvas IN-05…IN-11, IN-29, IN-30, B-93): the suggestion asked of music-core for the
/// chosen place, the digits sent to the page's layer, the 1–5 row's choices and «Сделать моими», worked on the controller's
/// piece, place, key and marks. A type of its own that the controller holds (`ScoreController.fingering`), with the
/// state it writes (`model`); the musician's own fingers are the marks' (`ScoreController.changeFingers`).
@MainActor
final class ScoreFingering {
    /// The suggestion, the fingers' tool and the note picked: what the panels show.
    let model = FingeringModel()
    /// The score fingered (`follow`).
    private weak var score: ScoreController?
    private var following: AnyCancellable?
    /// The piece's notes for VoiceOver's element «Нота» (FingerNotes), read as a notehead's tap begins to be taken,
    /// and the note it stood at last, which the next step goes on from once its digit is chosen.
    private(set) var notes = FingerNotes()
    private var stepped: String?
    /// The changes of the musician's own digits, one after another.
    private let changes = FingerChanges()

    /// What «Сделать моими» does on the notes shown (`FingeringModel.Keeping`).
    var keeping: FingeringModel.Keeping {
        if score?.piece?.draft != nil { return .draft }
        if score?.piece?.shownOnly != false { return .shownOnly }
        return score?.semitonesShown == 0 ? .keeps : .otherKey
    }

    /// The musician's own fingers on the page: none in another key, where they belong to the written notes (the 1.10
    /// plan's decision 5).
    var ownShown: [String: Int] {
        score?.semitonesShown == 0 ? score?.ownFingers ?? [:] : [:]
    }

    /// Holds `score` and from now follows its chosen place: another place has its suggestion asked for while «Пальцы» is open,
    /// and the last one's digits go while it is not. Once, by the controller that holds this.
    func follow(_ score: ScoreController) {
        self.score = score
        following = score.selectionModel.placeMoved.sink { [weak self] in Task { self?.placeChanged() } }
    }

    private func placeChanged() {
        if model.panelOpen { suggest() } else { close() }
    }

    /// The notes changed: a suggestion was for them as they were, and their ids may have changed (E-fingering-6).
    func notesChanged() {
        _ = model.close()
        if model.panelOpen { suggest() }
    }

    /// «Пальцы» of «Помощь в чтении» opened, which asks for the place's fingers and takes a tap on a digit, or closed.
    func show(panel: Bool) {
        model.show(panel: panel)
        stepped = nil
        if panel {
            Task { await readNotes() }
            suggest()
        }
        Task { await sendNow() }
    }

    /// «Показывать подсказку» turned.
    func show(hint on: Bool) {
        model.show(hint: on)
        if on { askAgain() }
        Task { await sendNow() }
    }

    /// The chosen place's fingers: music-core works them out for its notes, off the main thread. Nothing without a place or
    /// notes in it; a suggestion already there for the same notes stays as it is.
    private func suggest() {
        guard let score, let selection = score.selectionModel.selection, !selection.noteIds.isEmpty else { return close() }
        let passage = FingeringModel.Passage(onset: selection.onset, end: selection.end, notes: Set(selection.noteIds), keeping: keeping, semitones: score.semitonesShown)
        guard model.passage != passage || model.suggestion == nil else { return }
        if model.suggestion != nil { close() }
        Task { await ask(passage) }
    }

    private func askAgain() {
        if let passage = model.passage { Task { await ask(passage) } }
    }

    /// Asks music-core for the passage's fingers on the core's thread; the page is told the
    /// digits when the suggestion shown changed. No note is engraved again.
    private func ask(_ passage: FingeringModel.Passage) async {
        guard let score, let piece = score.piece else { return }
        let asked = model.ask(for: passage)
        let answer = await PieceCore(piece: piece.id).fingeringSuggest(asked.request)
        guard score.piece?.id == piece.id, model.answered(answer, to: asked) else { return }
        await sendNow()
    }

    /// A way chosen: its digits drawn, «Показывать подсказку» turned on for it.
    func choose(way strategy: String) {
        let another = model.choose(strategy)
        if !model.hintOn { return show(hint: true) }
        if another { Task { await sendNow() } }
    }

    /// Another place, or a view where it no longer belongs: the suggested digits go.
    func close() {
        _ = model.close()
        Task { await sendNow() }
    }

    /// «Сделать моими» (off while it would change nothing): the digits shown become the musician's own, one change of the
    /// marks, and the suggestion is off here, its ways kept.
    func keep() {
        guard let change = model.keep(own: ownShown) else { return }
        showOwn()
        changes.set(change, on: score) { [weak self] made in
            guard let self, let made else { return }
            self.model.noteKept(made)
            Task { await self.sendNow() }
        }
    }

    /// «Вернуть» under «Сделать моими»: those digits go back to what they were, and the suggestion is there again.
    func undoKept() {
        guard let kept = model.undoneKept() else { return }
        changes.takeBack(kept, on: score) { [weak self] in self?.askAgain() }
    }

    /// The layer of the musician's digits shown: a digit of theirs just set must be seen (review of #1081).
    private func showOwn() {
        if let marks = score?.marksModel, !marks.fingeringShown { marks.showFingering(true) }
    }

    /// «Отменить» of the pencil's capsule while its fingers' tool is on (B-93): the last digit set or taken away with
    /// the tool goes back.
    func undoDigit() {
        guard let last = model.undoneDigit() else { return }
        model.ownChanged(last)
        changes.takeBack(last, on: score)
    }

    /// The pencil's fingers' tool taken or put away: the page takes a notehead's tap for the 1–5 row, or no longer does.
    func take(tool: Bool) {
        guard (model.taking == .tool) != tool else { return }
        model.take(tool: tool)
        stepped = nil
        if tool {
            showOwn()
            Task { await readNotes() }
        }
        Task { await sendNow() }
    }

    /// A notehead or a digit tapped while the page takes them (`PageEvent.finger`): the note waits for its digit, ringed.
    func pick(note id: String) {
        guard model.pick(id, own: ownShown, ownEditable: keeping == .keeps) else { return }
        Task { await sendNow() }
    }

    /// VoiceOver's element «Нота» swiped up (`forward`) or down: the next or the previous note that can take a digit
    /// is picked, as a tap on its head picks it, from the chosen place's start when none was, and the notes go to it.
    func stepNote(forward: Bool) {
        guard let score else { return }
        let (own, editable) = (ownShown, keeping == .keeps)
        let from = model.picked?.noteId ?? stepped
        guard let note = notes.step(from: from, forward: forward, at: score.selectionModel.selection?.onset ?? 0, takes: { [model] in
            model.canPick($0.id, own: own, ownEditable: editable)
        }) else { return }
        stepped = note.id
        pick(note: note.id)
        Task { await score.reveal(note.onset) }
    }

    private func readNotes() async {
        guard let piece = score?.piece else { return }
        let read = await PieceCore(piece: piece.id).roll(nil).value.map(FingerNotes.init(roll:)) ?? FingerNotes()
        if score?.piece?.id == piece.id { notes = read }
    }

    /// A finger or «Убрать цифру» chosen in the 1–5 row: the musician's own fingering changed, and the suggestion that shows
    /// asked again around it, for their fingers in the passage are its conditions.
    func choose(finger: Int?) {
        if let change = model.choose(finger, own: ownShown) {
            showOwn()
            changes.set(change, on: score) { [weak self] made in
                guard let self, let made else { return }
                self.model.ownChanged(made)
                self.model.noteDigit(made)
                if self.model.hintOn, self.model.passage?.notes.isDisjoint(with: made.notes) == false { self.askAgain() }
            }
        }
        Task { await sendNow() }
    }

    /// The page told after each render and as the fingers, the suggestion or the tool change: the musician's own digits
    /// and the suggested ones to draw over the notes, whether a notehead takes a tap for the 1–5 row, or the notes whose digits
    /// do, and the note picked. A suggestion for other semitones goes first.
    func sendNow() async {
        guard let score else { return }
        if let passage = model.passage, passage.semitones != score.semitonesShown { notesChanged() }
        let own = ownShown
        func texts(_ fingers: [FingerPick]) -> [[String: Any]] { fingers.map { ["id": $0.noteId, "text": String($0.finger)] } }
        await score.scorePage.send(.fingering, [
            "notes": model.taking == .tool,
            "digits": model.tappable(own: own, ownEditable: keeping == .keeps),
            "own": texts(own.sorted { $0.key < $1.key }.map { FingerPick(noteId: $0.key, finger: $0.value) }),
            "suggested": texts(model.shown(own: own)),
            "picked": model.picked?.noteId as Any? ?? NSNull(),
        ] as [String: Any])
    }
}
