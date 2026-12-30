import Foundation

/// The fingering on the score (ADR 0039; canvas B-92, O-01, B-93): the suggestion asked of music-core for the chosen
/// place, the digits sent to the page's layer, the 1–5 row's choices and «Оставить как свои», worked on the controller's
/// piece, place, key and marks. A type of its own that the controller holds (`ScoreController.fingering`), with the
/// state it writes (`model`); the musician's own fingers are the marks' (`ScoreController.changeFingers`).
@MainActor
final class ScoreFingering {
    /// The suggestion, the fingers' tool and the note picked: what the panels show.
    let model = FingeringModel()
    /// The score fingered; set once, by the controller that holds this.
    weak var score: ScoreController?
    /// «Оставить как свои» made the digits the musician's own: told to the screen, whose notice says so with the
    /// way back (`undoKept`).
    var kept: (@MainActor () -> Void)?
    /// The piece's notes for VoiceOver's element «Нота» (FingerNotes), read as a notehead's tap begins to be taken,
    /// and the note it stood at last, which the next step goes on from once its digit is chosen.
    private(set) var notes = FingerNotes()
    private var stepped: String?
    /// The changes of the musician's own digits, one after another.
    private let changes = FingerChanges()

    /// What «Оставить как свои» does on the notes shown (`FingeringModel.Keeping`).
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

    /// «Подсказка пальцев» for the chosen place: music-core works the fingers out for its notes, off the main thread.
    /// Nothing without a place or notes in it.
    func suggest() {
        guard let score, let selection = score.selectionModel.selection, !selection.noteIds.isEmpty else { return close() }
        let passage = FingeringModel.Passage(onset: selection.onset, end: selection.end, notes: Set(selection.noteIds), keeping: keeping, semitones: score.semitonesShown)
        Task { await ask(passage) }
    }

    /// Asks music-core for the passage's fingers, with those pinned so far, on the core's thread; the page is told the
    /// digits when the suggestion shown changed. No note is engraved again.
    private func ask(_ passage: FingeringModel.Passage) async {
        guard let score, let piece = score.piece else { return }
        let asked = model.ask(for: passage, own: ownShown)
        let answer = await PieceCore(piece: piece.id).fingeringSuggest(asked.request)
        guard score.piece?.id == piece.id, model.answered(answer, to: asked) else { return }
        await sendNow()
    }

    /// Another way chosen: its digits drawn.
    func choose(way strategy: String) {
        guard model.choose(strategy) else { return }
        Task { await sendNow() }
    }

    /// «Убрать», the tools closed, or a view where it no longer belongs: the suggested digits go.
    func close() {
        _ = model.close()
        Task { await sendNow() }
    }

    /// «Оставить как свои» (off while it would change nothing): the digits shown become the musician's own, one change
    /// of the marks; the line with «Отменить» says so. The suggestion stays, worked out round them now (IN-02).
    func keep() {
        guard let change = model.keep(own: ownShown) else { return }
        changes.set(change, on: score) { [weak self] made in
            guard let self, let made else { return }
            model.noteKept(made)
            kept?()
            askAgain(after: made)
        }
    }

    /// «Вернуть» after «Оставить как свои»: those digits go back to what they were.
    func undoKept() {
        guard let kept = model.closeKept() else { return }
        changes.takeBack(kept, on: score) { [weak self] in self?.askAgain(after: kept) }
    }

    /// «Отменить» of the pencil's capsule while its fingers' tool is on (B-93): the last digit set or taken away with
    /// the tool goes back.
    func undoDigit() {
        guard let last = model.undoneDigit() else { return }
        changes.takeBack(last, on: score) { [weak self] in self?.askAgain(after: last) }
    }

    /// The musician's own fingers in the passage of the suggestion shown are its conditions: once `change` changed them it is
    /// asked again.
    private func askAgain(after change: FingerChange) {
        guard let passage = model.passage, !change.notes.isDisjoint(with: passage.notes) else { return }
        Task { await ask(passage) }
    }

    /// The pencil's fingers' tool turned on or off, or «Закрепить свой палец» of the open suggestion: the page takes a
    /// notehead's tap for the 1–5 row, or no longer does.
    func take(_ taking: FingeringModel.Taking?) {
        guard model.taking != taking else { return }
        model.take(taking)
        // A digit set must be seen: the tool shows the layer of the musician's digits (review of #1081).
        if taking == .tool, let marks = score?.marksModel, !marks.fingeringShown { marks.showFingering(true) }
        stepped = nil
        if taking != nil { Task { await readNotes() } }
        Task { await sendNow() }
    }

    /// A notehead tapped while the page takes them (`PageEvent.finger`): the note waits for its digit, ringed.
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

    /// «Как называть ноты» changed: the notes VoiceOver steps along are named so.
    func renamed() {
        if model.taking != nil { Task { await readNotes() } }
    }

    private func readNotes() async {
        guard let piece = score?.piece else { return }
        let read = await PieceCore(piece: piece.id).roll(nil).value.map(FingerNotes.init(roll:)) ?? FingerNotes()
        if score?.piece?.id == piece.id { notes = read }
    }

    /// A finger or «Убрать цифру» chosen in the 1–5 row: the suggestion asked again around a pinned finger, or the
    /// musician's own fingering changed.
    func choose(finger: Int?) {
        switch model.choose(finger, own: ownShown) {
        case .askAgain:
            if let passage = model.passage { Task { await ask(passage) } }
        case .own(let change):
            changes.set(change, on: score) { [weak self] made in
                guard let self, let made else { return }
                model.noteDigit(made)
                askAgain(after: made)
            }
        case nil:
            break
        }
        Task { await sendNow() }
    }

    /// The page told after each render and as the fingers, the suggestion or the tool change: the musician's own digits
    /// and the suggested ones to draw over the notes, where the ways differ, whether a notehead takes a tap for the 1–5
    /// row, and the note picked; no suggested ones while another help is in the notes (`ReadingHelpModel`). A suggestion for other semitones goes first.
    func sendNow() async {
        guard let score else { return }
        if let passage = model.passage, passage.semitones != score.semitonesShown { return close() }
        let own = ownShown
        func texts(_ fingers: [FingerPick]) -> [[String: Any]] { fingers.map { ["id": $0.noteId, "text": String($0.finger)] } }
        await score.scorePage.send(.fingering, [
            "notes": model.taking != nil,
            "own": texts(own.sorted { $0.key < $1.key }.map { FingerPick(noteId: $0.key, finger: $0.value) }),
            "suggested": texts(score.reading.model.fingersShown ? model.shown(own: own) : []),
            "differ": model.differ(own: own),
            "picked": model.picked?.noteId as Any? ?? NSNull(),
        ] as [String: Any])
    }
}
