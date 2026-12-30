import Combine
import SwiftUI

/// The selection on the score and what goes with it (ADR 0031 section 3, S1): the passage selected, its Undo and Redo
/// (#511 11), the event of a clear or a replace (`toast`, which the screen tells with the way back), and the piece's
/// phrases (the phrases spec, v1.2) with their edits' Undo and Redo. It owns this state and the rules of its own that need
/// nothing else: the history's steps, kept for the piece beside the screen (SelectionHistories), and selecting and reading
/// the phrases through music-core (`select`, `loadPhrases`). What follows a new selection (the page, the play range)
/// and a clear are ScoreController's, the composition root, which takes the selection away (`answered(nil)`).
@MainActor
final class SelectionModel: ObservableObject {
    /// A clear or a replace of the selection, which the screen tells with the way back.
    struct Toast: Equatable {
        var replaced: Bool
        var id = UUID()
    }

    /// How long a clear or a replace stays the latest (Andrei, 2026-11-14), in seconds.
    static let toastSeconds = 6.0

    /// The musician's own phrases of the piece, whose starts are marked on the score (decision record 0043).
    @Published private(set) var phrases: PiecePhrases?
    /// The edits of the phrases, each one step of their own Undo and Redo: from the phrases before it (`previous`) to those
    /// it left (`state`), each with where the bookmarks stood, while the screen is open.
    @Published private(set) var phraseSteps = SelectionHistory<PhraseStand>()
    /// The passage selected on the score: a bar tapped, or bars chosen by a long press and a drag.
    @Published private(set) var selection: ScoreSelection?
    /// The place a tool took by itself where none was chosen (PolkaToolsLine asks for it, `select`'s `byTool`). Selected as any other, it is
    /// none of the musician's (`chosen`): a step from it is one from no place, and the piece is not left at it.
    @Published private(set) var taken: Range<Double>?
    /// `chosen`'s stretch, told once the selection and whose it is are both set: what stands in the musician's place follows it.
    @Published private(set) var chosenPlace: Range<Double>?
    /// The selection's Undo and Redo (#511 11, SelectionHistory), kept for the piece beside the screen (SelectionHistories).
    @Published private(set) var steps = SelectionHistory<SelectionSpan>()
    /// A clear or a replace, for a while after it (#511 11); nil while none is recent.
    @Published private(set) var toast: Toast?
    /// How the selection changed last (17.12, kit «Курсор звука, место и что звучит»): the kind of the step the player's
    /// gesture made, which the sound's one cursor follows; nil for a change that is no step of theirs (the resume point,
    /// Undo, Redo). Set before the selection itself, so whoever reads the new selection reads this with it.
    private(set) var changed: SelectionHistory<SelectionSpan>.Step.Kind?
    /// The player chose a place now, the one that was chosen already too, which changes nothing else here.
    let chose = PassthroughSubject<Void, Never>()
    /// The piece as its selection's history knows it (SelectionHistories.key).
    private var historyKey: String?

    /// The place the musician chose, or none.
    var chosen: ScoreSelection? { selection.flatMap { took($0) ? nil : $0 } }

    /// Whether `place` is the one a tool took.
    func took(_ place: ScoreSelection) -> Bool { taken == place.onset..<place.end }

    /// The selection as music-core answered it (a select, a clear), or none; `byTool` for one a tool asked for by itself.
    func answered(_ selection: ScoreSelection?, byTool: Bool = false) {
        if selection == nil { taken = nil }
        // Whoever reads a tool's selection as it is told reads whose it is with it.
        if byTool { taken = selection.map { $0.onset..<$0.end } }
        self.selection = selection
        if !byTool, taken != nil { taken = nil }
        let place = chosen.map { $0.onset..<$0.end }
        if place != chosenPlace { chosenPlace = place }
    }

    /// Selects through music-core in the piece (`piece`), which keeps the selection within what a selection may hold:
    /// `step` false for a selection the player did not make now (the resume point, Undo), `picked` for notes picked one by
    /// one (v0.6.2), which the selection then names, `replaces` for a new selection in place of the one there was,
    /// `byTool` for the place a tool takes.
    /// Returns false when music-core refused it.
    func select(in piece: Int32, request: String, gesture: String?, step: Bool, picked: Bool, replaces: Bool, byTool: Bool = false) async -> Bool {
        let answer = await PieceCore(piece: piece).select(request)
        guard var chosen = answer.value?.selection.map(ScoreSelection.init) else { return false }
        if picked { chosen.picked = chosen.noteIds }
        if step {
            record(from: selection, to: chosen, gesture: gesture, replaces: replaces)
        } else {
            changed = nil
        }
        answered(chosen, byTool: byTool)
        if step { chose.send() }
        return true
    }

    /// The piece's phrases, as the musician set them (none until they do).
    func loadPhrases(of piece: Int32) async {
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.phrases) }
        phrases = PiecePhrases(answer: answer)
    }

    /// An edit of the phrases (`phrases.edit`: a boundary set, moved, which music-core snaps to the nearest note, or taken
    /// away, a phrase divided or named): the phrases as they are now and one step of their history
    /// (none for an edit that left them as they were). The selection stays as it is (nothing about the phrases changes
    /// it). Returns false when music-core refused it.
    func editPhrases(in piece: Int32, _ request: String) async -> Bool {
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.phrasesEdit, request) }
        guard let edited = PiecePhrases(answer: answer) else { return false }
        phrases = edited
        if let previous = edited.previous, previous != edited.state {
            _ = phraseSteps.record(from: PhraseStand(state: previous, bookmarks: edited.previousBookmarks),
                                   to: PhraseStand(state: edited.state, bookmarks: edited.bookmarks))
        }
        return true
    }

    /// Undo (`redo` false) or Redo of an edit of the phrases: music-core puts back the state the step went from (or to),
    /// once the one it left is the state in force; otherwise the step goes from the history (`PhraseStand.request`). The bookmarks go back with it.
    /// The selection stays as it is. Returns false when music-core refused it or there was no step.
    func stepPhrases(in piece: Int32, redo: Bool) async -> Bool {
        guard let step = redo ? phraseSteps.redo() : phraseSteps.undo(), let from = redo ? step.before : step.after,
              let to = redo ? step.after : step.before else { return false }
        let request = to.request(from: from)
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.phrasesEdit, request) }
        guard let restored = PiecePhrases(answer: answer) else {
            phraseSteps.dropLast(undone: !redo)
            return false
        }
        phrases = restored
        return true
    }

    /// Where a shelf arrow goes (`phrases.neighbour`, brief 4.3.12): the neighbouring phrase, counted from the place's
    /// start or, with none, from the cursor; by parts only while the place is a part. nil where there is none on that
    /// side, with no phrases, or when music-core refused the call.
    func neighbour(in piece: Int32, of place: Range<Double>?, cursor: Double, after: Bool) async -> Range<Double>? {
        let chosen = place.map { "\"place\": {\"onset\": \(Int($0.lowerBound)), \"end\": \(Int($0.upperBound))}, " } ?? ""
        let request = "{\(chosen)\"cursor\": \(Int(cursor)), \"after\": \(after)}"
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.phrasesNeighbour, request) }
        guard let found = FacadeAnswer.decode(PhraseNeighbourAnswer.self, answer, of: "phrases.neighbour")?.place,
              let onset = found.onset, let end = found.end, onset < end else { return nil }
        return onset..<end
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
        let before = before.flatMap { took($0) ? nil : $0 }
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

    /// The history as it was before a touch that was the palm's (PalmTouches): the steps since are gone, and the toast with
    /// them; false when there are none. The owner selects the place before again.
    func takeBack(to before: SelectionHistory<SelectionSpan>) -> Bool {
        guard steps.done != before.done else { return false }
        steps = before
        toast = nil
        if let historyKey { SelectionHistories.keep(steps, of: historyKey) }
        return true
    }

    /// The history after a step was taken back or done again: the toast goes, and the history is kept.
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
