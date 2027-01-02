import Foundation

/// The fingering on the score (ADR 0039; canvas IN-29, IN-30, B-93): the suggestion asked of music-core for the musician's
/// place or the piece while «Пальцы» wants it, the digits sent to the page's layer and the 1–5 row's choices, worked on the controller's
/// piece, place, key and marks. A type of its own that the controller holds (`ScoreController.fingering`), with the
/// state it writes (`model`); the musician's own fingers are the marks' (`ScoreController.changeFingers`), and whether the
/// suggested ones show is the reading help's (`ReadingHelpModel`), which has this `follow` as the help or the place changes.
@MainActor
final class ScoreFingering {
    /// The suggestion, what takes a notehead's tap and the note picked: what the panels show.
    let model = FingeringModel()
    /// The score fingered; set once, by the controller that holds this.
    weak var score: ScoreController?
    /// Whether a try stands in the piece somewhere in a place: no fingers are suggested there and no own digits set, for its notes are not the piece's.
    var tried: (Range<Double>) -> Bool = { _ in false }
    /// The piece's notes for VoiceOver's element «Нота» (FingerNotes), read as a notehead's tap begins to be taken,
    /// and the note it stood at last, which the next step goes on from once its digit is chosen.
    private(set) var notes = FingerNotes()
    private var stepped: String?
    /// The changes of the musician's own digits, one after another.
    private let changes = FingerChanges()

    /// Whether the musician's own digits are set on the notes shown (`FingeringModel.Keeping`).
    var keeping: FingeringModel.Keeping {
        if score?.piece?.draft != nil { return .draft }
        if score?.piece?.shownOnly != false { return .shownOnly }
        if let place = score?.selectionModel.selection, tried(place.onset..<place.end) { return .tried }
        return score?.semitonesShown == 0 ? .keeps : .otherKey
    }

    /// The musician's own fingers on the page: none in another key, where they belong to the written notes (the 1.10
    /// plan's decision 5).
    var ownShown: [String: Int] {
        score?.semitonesShown == 0 ? score?.ownFingers ?? [:] : [:]
    }

    // MARK: - The suggestion

    /// The passage fingers are wanted for now, while «Пальцы» is the help open or its digits are in the notes: the musician's place or the
    /// piece (`ReadingHelpModel.fingersAt`); nil for a place with no notes, and where a try stands.
    private var wanted: FingeringModel.Passage? {
        guard let score, score.piece != nil, score.reading.model.help == .fingers || score.reading.model.fingersShown, !tried(stretch) else { return nil }
        guard let place else { return FingeringModel.Passage(place: nil, keeping: keeping, semitones: score.semitonesShown) }
        guard !place.noteIds.isEmpty else { return nil }
        return FingeringModel.Passage(place: .init(onset: place.onset, end: place.end, notes: Set(place.noteIds)), keeping: keeping, semitones: score.semitonesShown)
    }

    /// The musician's place, where the fingers are of it; nil where they are of the piece.
    private var place: ScoreSelection? {
        score?.selectionModel.chosen.flatMap { score?.reading.model.fingersAt.stretch(hasPlace: true) == .chosen ? $0 : nil }
    }

    /// Where the suggested fingers are wanted: that place, or the whole piece, however long.
    var stretch: Range<Double> { place.map { $0.onset..<$0.end } ?? 0..<Double.infinity }

    /// The help or the place changed: the suggestion is asked for what is wanted now, or goes, and the page is told.
    func follow() {
        askIfNew()
        Task { await sendNow() }
    }

    /// The page told after each render; notes that changed, or another key, have their fingers asked anew.
    func rendered() async {
        askIfNew()
        if model.taking != nil { Task { await readNotes() } }
        await sendNow()
    }

    private func askIfNew() {
        let wanted = self.wanted
        guard wanted != model.passage else { return }
        // «Нота» steps from the start of the new place.
        if model.taking == .panel { stepped = nil }
        if let wanted { ask(wanted) } else { model.close() }
    }

    /// Asks music-core for the passage's fingers on its own thread; the page is told the
    /// digits when the suggestion shown changed. No note is engraved again.
    private func ask(_ passage: FingeringModel.Passage) {
        guard let id = score?.piece?.id else { return }
        let asked = model.ask(for: passage)
        Task {
            let answer = await PieceCore(piece: id).fingeringSuggest(asked.request)
            guard score?.piece?.id == id, model.answered(answer, to: asked) else { return }
            await sendNow()
        }
    }

    /// The musician's own fingers in the passage are the suggestion's conditions: once `change` changed them it is
    /// asked again.
    private func askAgain(after change: FingerChange) {
        guard let passage = model.passage, change.notes.contains(where: passage.holds) else { return }
        ask(passage)
    }

    /// Another way chosen: its digits drawn.
    func choose(way strategy: String) {
        model.choose(way: strategy)
        Task { await sendNow() }
    }

    // MARK: - A digit of the musician's own

    /// The pencil's fingers' tool turned on or off: the page takes a notehead's tap for the 1–5 row, or no longer does.
    func take(tool: Bool) {
        model.take(tool: tool)
        // A digit set must be seen: the tool shows the layer of the musician's digits (review of #1081).
        if tool { showOwn() }
        takingChanged()
    }

    /// «Пальцы» of «Помощь в чтении» opened or closed: so for the notes of its place.
    func show(panel: Bool) {
        model.show(panel: panel)
        takingChanged()
    }

    private func takingChanged() {
        stepped = nil
        if model.taking != nil { Task { await readNotes() } }
        Task { await sendNow() }
    }

    private func showOwn() {
        if let marks = score?.marksModel, !marks.fingeringShown { DeviceSettings.shared.set("layers.fingering", "on") }
    }

    /// A notehead or its digit tapped while the page takes them (`PageEvent.finger`): the note waits for its digit, ringed. On a piece
    /// opened only to read none does, and the screen says why.
    func pick(note id: String) {
        let editable = keeping == .keeps
        guard let score, model.canPick(id, ownEditable: editable), score.piece?.triesChange() == true else { return }
        model.pick(id, own: ownShown, ownEditable: editable, suggested: score.reading.model.fingersShown)
        Task { await sendNow() }
    }

    /// VoiceOver's element «Нота» swiped up (`forward`) or down: the next or the previous note that can take a digit
    /// is picked, as a tap on its head picks it, from the chosen place's start when none was, and the notes go to it.
    func stepNote(forward: Bool) {
        guard let score else { return }
        let editable = keeping == .keeps
        let from = model.picked?.noteId ?? stepped
        guard let note = notes.step(from: from, forward: forward, at: score.selectionModel.selection?.onset ?? 0, takes: { [model] in
            model.canPick($0.id, ownEditable: editable)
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

    /// A finger or «Убрать цифру» chosen in the 1–5 row: the musician's own fingering changed, to be seen, and the
    /// suggestion asked again around it.
    func choose(finger: Int?) {
        if let change = model.choose(finger, own: ownShown) {
            showOwn()
            changes.set(change, on: score) { [weak self] made in
                guard let self, let made else { return }
                model.noteDigit(made)
                askAgain(after: made)
            }
        }
        Task { await sendNow() }
    }

    /// «Отменить» of the pencil's capsule while its fingers' tool is on (B-93): the last digit set or taken away with
    /// the tool goes back.
    func undoDigit() {
        guard let last = model.undoneDigit() else { return }
        changes.takeBack(last, on: score) { [weak self] in self?.askAgain(after: last) }
    }

    // MARK: - The page

    /// The page told as the fingers, the suggestion or what takes a tap change: which notes take one for the 1–5 row, the
    /// musician's own digits, the suggested ones while they are the help in the notes, and the note picked.
    func sendNow() async {
        guard let score else { return }
        let own = ownShown
        func texts(_ fingers: [FingerPick]) -> [[String: Any]] { fingers.map { ["id": $0.noteId, "text": String($0.finger)] } }
        await score.scorePage.send(.fingering, [
            "notes": tapped,
            "own": texts(own.sorted { $0.key < $1.key }.map { FingerPick(noteId: $0.key, finger: $0.value) }),
            "suggested": texts(score.reading.model.fingersShown ? model.shown(own: own) : []),
            "picked": model.picked?.noteId as Any? ?? NSNull(),
        ] as [String: Any])
    }

    /// The notes whose tap the page names, as it is told: all with the pencil's tool, the place's or the piece's where digits can be set with «Пальцы» open.
    private var tapped: Any {
        switch model.taking {
        case .tool: return "all"
        case .panel:
            guard keeping == .keeps, let passage = model.passage else { return [String]() }
            return passage.place.map { $0.notes.sorted() as Any } ?? "all"
        case nil: return [String]()
        }
    }
}
