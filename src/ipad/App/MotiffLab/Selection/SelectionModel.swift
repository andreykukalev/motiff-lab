import SwiftUI

/// The selection on the score and what goes with it (ADR 0031 section 3, S1): the passage selected, its Undo and Redo
/// (#511 11), the event of a clear or a replace (`toast`, which the screen tells with the way back), and the piece's
/// phrases (the phrases spec, v1.2) with their edits' Undo and Redo. It owns this state and the rules of its own that need
/// nothing else: the history's steps, kept for the piece beside the screen (SelectionHistories), and selecting and reading
/// the phrases through music-core (`select`, `loadPhrases`). What follows a new selection (the page, the play range,
/// Expand) and a clear are ScoreController's, the composition root, which takes the selection away (`answered(nil)`).
@MainActor
final class SelectionModel: ObservableObject {
    /// A clear or a replace of the selection, which the screen tells with the way back.
    struct Toast: Equatable {
        var replaced: Bool
        var id = UUID()
    }

    /// An edit of the phrases as their history keeps it: the edits it went from or to, and the number music-core answered
    /// for it ("step"), which its Undo and Redo send back so the phrase anchors come back exactly as they were (#318); nil
    /// for a step music-core no longer keeps, whose anchors then follow the edits.
    struct PhraseStep: Equatable {
        var edits: PhraseLevelEdits
        var number: Int?
    }

    /// How long a clear or a replace stays the latest (Andrei, 2026-11-14), in seconds.
    static let toastSeconds = 6.0

    /// The piece's phrases, whose starts are marked on the score (the phrases spec, decision 1).
    @Published private(set) var phrases: PiecePhrases?
    /// The edits of the phrases' boundaries, each one step of their own Undo and Redo (the phrases spec, v1.2 i-3a): from
    /// the edits before it (`previous`) to those it left (`edits`), with its number (`step`), while the screen is open.
    @Published private(set) var phraseSteps = SelectionHistory<PhraseStep>()
    /// The passage selected on the score: a bar tapped, or bars chosen by a long press and a drag.
    @Published private(set) var selection: ScoreSelection?
    /// The selection's Undo and Redo (#511 11, SelectionHistory), kept for the piece beside the screen (SelectionHistories).
    @Published private(set) var steps = SelectionHistory<SelectionSpan>()
    /// A clear or a replace, for a while after it (#511 11); nil while none is recent.
    @Published private(set) var toast: Toast?
    /// How the selection changed last (17.12, kit «Курсор звука, место и что звучит»): the kind of the step the player's
    /// gesture made, which the sound's one cursor follows; nil for a change that is no step of theirs (the resume point,
    /// Undo, Redo). Set before the selection itself, so whoever reads the new selection reads this with it.
    private(set) var changed: SelectionHistory<SelectionSpan>.Step.Kind?
    /// The piece as its selection's history knows it (SelectionHistories.key).
    private var historyKey: String?
    /// «Привязать заново» is on its way to music-core: a second tap meanwhile does nothing (E-insights-4).
    private var reattaching = false

    /// The selection as music-core answered it (a select, a clear), or none.
    func answered(_ selection: ScoreSelection?) {
        self.selection = selection
    }

    /// Selects through music-core in the piece (`piece`), which keeps the selection within what a selection may hold:
    /// `step` false for a selection the player did not make now (the resume point, Undo), `picked` for notes picked one by
    /// one (v0.6.2), which the selection then names, `replaces` for a new selection in place of the one there was.
    /// Returns false when music-core refused it.
    func select(in piece: Int32, request: String, gesture: String?, step: Bool, picked: Bool, replaces: Bool) async -> Bool {
        let answer = await PieceCore(piece: piece).select(request)
        guard var chosen = answer.value?.selection.map(ScoreSelection.init) else { return false }
        if picked { chosen.picked = chosen.noteIds }
        if step {
            record(from: selection, to: chosen, gesture: gesture, replaces: replaces)
        } else {
            changed = nil
        }
        answered(chosen)
        return true
    }

    /// The piece's phrases, as music-core finds them and the player set them.
    func loadPhrases(of piece: Int32) async {
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.phrases) }
        phrases = PiecePhrases(answer: answer)
    }

    /// An edit of the phrases' boundaries (`phrases.edit`: a mark moved, which music-core snaps to the nearest note, a
    /// boundary removed or put back where it was found): the phrases as they are now and one step of their history (none
    /// for an edit that left the edits as they were). The selection stays as it is (the phrases spec: nothing about phrase
    /// marks changes it). Returns false when music-core refused it.
    func editPhrases(in piece: Int32, _ request: String) async -> Bool {
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.phrasesEdit, request) }
        guard let edited = PiecePhrases(answer: answer) else { return false }
        phrases = edited
        let before = edited.previous.map { PhraseStep(edits: $0, number: edited.step) }
        _ = edited.edits.flatMap { phraseSteps.record(from: before, to: PhraseStep(edits: $0, number: edited.step)) }
        return true
    }

    /// Undo (`redo` false) or Redo of an edit of the phrases: music-core puts back the edits the step went from (or to),
    /// once those it left are the edits in force; otherwise the step goes from the history (c-2's `restore` and
    /// `expected`). With the step's number (c-14d's "step") the phrase anchors come back as the step found or left them.
    /// The selection stays as it is. Returns false when music-core refused it or there was no step.
    func stepPhrases(in piece: Int32, redo: Bool) async -> Bool {
        guard let step = redo ? phraseSteps.redo() : phraseSteps.undo(), let from = redo ? step.before : step.after,
              let to = redo ? step.after : step.before else { return false }
        let number = from.number.map { ", \"step\": \($0)" } ?? ""
        let request = "{\"restore\": \(to.edits.json), \"expected\": \(from.edits.json)\(number)}"
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.phrasesEdit, request) }
        guard let restored = PiecePhrases(answer: answer) else {
            phraseSteps.dropLast(undone: !redo)
            return false
        }
        phrases = restored
        return true
    }

    /// «Привязать заново» (#318, `phrases.reattach`): every phrase anchor that matches no phrase since the notes or their
    /// analysis changed attached again, with what is attached to it, to the phrase that holds its start, else that it
    /// overlaps most; the phrases as they are then (no Undo: no boundary moves). Returns how many were, nil when refused
    /// or while one is on its way. Nothing about the selection changes.
    func reattachPhrases(in piece: Int32) async -> Int? {
        // E-insights-4: a second tap while the first is on its way attaches nothing more.
        guard !reattaching else { return nil }
        reattaching = true
        defer { reattaching = false }
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.phrasesReattach) }
        guard let reattached = PiecePhrases(answer: answer) else { return nil }
        phrases = reattached
        return reattached.reattached ?? 0
    }

    /// Another piece shown: its selection's history, as it was kept beside the screen.
    func open(_ piece: OpenPiece) {
        let key = SelectionHistories.key(piece)
        historyKey = key
        steps = SelectionHistories.history(of: key)
        phraseSteps = SelectionHistory()
    }

    /// A change of the selection the player made: a step of the history, or a part of its gesture's step, whose kind is
    /// `changed` (a gesture that ends where its step began changed no more than an edge). A clear or a replace shows
    /// «Вернуть»; any other step puts it away, as it would no longer take back the clear.
    func record(from before: ScoreSelection?, to after: ScoreSelection?, gesture: String?, replaces: Bool = false) {
        guard let historyKey else {
            changed = nil
            return
        }
        let step = steps.record(from: SelectionSpan(before), to: SelectionSpan(after), gesture: gesture, replaces: replaces)
        changed = step?.kind ?? (gesture == nil ? nil : .change)
        SelectionHistories.keep(steps, of: historyKey)
        switch step?.kind {
        case .clear?, .replace?:
            showToast(replaced: step?.kind == .replace)
        case nil where gesture == nil:
            break
        default:
            toast = nil
        }
    }

    /// The step Undo takes back, kept as taken; nil when there is none.
    func undo() -> SelectionHistory<SelectionSpan>.Step? {
        kept(steps.undo())
    }

    /// The step Redo does again, kept as done; nil when there is none.
    func redo() -> SelectionHistory<SelectionSpan>.Step? {
        kept(steps.redo())
    }

    /// The step of a gesture cancelled after its hold took the selection away, gone from the history; nil for none.
    func revert(_ gesture: String) -> SelectionHistory<SelectionSpan>.Step? {
        kept(steps.revert(gesture))
    }

    /// The history after a step was taken back, done again or reverted: the toast goes, and the history is kept.
    private func kept(_ step: SelectionHistory<SelectionSpan>.Step?) -> SelectionHistory<SelectionSpan>.Step? {
        guard let step else { return nil }
        toast = nil
        if let historyKey { SelectionHistories.keep(steps, of: historyKey) }
        return step
    }

    private func showToast(replaced: Bool) {
        let shown = Toast(replaced: replaced)
        toast = shown
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.toastSeconds))
            if self?.toast == shown { self?.toast = nil }
        }
    }
}
