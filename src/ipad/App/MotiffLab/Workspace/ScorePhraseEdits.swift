import Foundation

/// An edit of a boundary with the pencil's tool (canvas B-17): one set at a tick, the one at a tick taken away, or one
/// moved from a tick to another.
enum PhraseBoundaryEdit: Equatable, Sendable {
    case set(Double)
    case remove(Double)
    case move(from: Double, to: Double)

    /// The edit as `phrases.edit` takes it.
    var request: String {
        switch self {
        case .set(let at): "{\"start\": \(Int(at))}"
        case .remove(let at): "{\"remove\": \(Int(at))}"
        case let .move(from, to): "{\"move\": {\"from\": \(Int(from)), \"to\": \(Int(to))}}"
        }
    }
}

/// The musician's phrases edited on the sheet (decision record 0043; kit «Полка», canvas B-17, F-11): with the pencil's
/// boundary tool a tap sets a boundary or takes away the one there and a boundary dragged moves (music-core snaps it);
/// «Разделить здесь» divides a phrase into parts; «Назвать» names a phrase or a part. Each edit is one step of the
/// phrases' own Undo and Redo (SelectionModel's), never ⌘Z's (Andrei, 2026-11-20). Nothing here changes the selection
/// by itself; «Вся фраза» takes a selection inside a phrase out to it.
extension ScoreController {
    /// The piece's beats with their bar and beat, handed in once the sound has loaded: the signs' labels and a dragged
    /// boundary's words name the bars by them, so the signs are drawn again with them when they change.
    func setBarBeats(_ places: BarBeats) {
        guard places != barBeats else { return }
        barBeats = places
        Task { await drawPhraseMarks() }
    }

    /// A tap or a drag of the pencil's boundary tool on the page: the boundary set, taken away or moved through
    /// music-core, then told (`boundaryEdited`) unless it was refused. Changes the phrases and their Undo.
    func editBoundary(_ edit: PhraseBoundaryEdit) {
        Task {
            let before = selectionModel.phrases
            guard await editPhrases(edit.request) else { return }
            boundaryEdited?(edit, before)
        }
    }

    /// «Начать фразу здесь»: a boundary at the selection's first note, where the phrase before ends and the next starts.
    func startPhrase() {
        guard let selection = selectionModel.selection else { return }
        Task { await editPhrases("{\"start\": \(Int(selection.onset))}") }
    }

    /// «Вся фраза» in the selection menu: a selection inside a phrase taken out to the whole phrase, one step of its history.
    func selectWholePhrase() {
        guard let unit = selectionModel.phrases?.unit(enclosing: selectionModel.selection) else { return }
        Task { await select(unit.selectableOnset, unit.selectableEnd) }
    }

    /// An edit of the phrases through music-core (`phrases.edit`), the signs drawn again after it, also when it was
    /// refused (a boundary the page lifted stands where it is). Returns false when music-core refused it.
    /// Changes the phrases and their Undo.
    @discardableResult
    func editPhrases(_ request: String) async -> Bool {
        guard let piece else { return false }
        let done = await selectionModel.editPhrases(in: piece.id, request)
        await drawPhraseMarks()
        return done
    }

    /// Undo (`redo` false) or Redo of the last edit of the phrases; the signs drawn again as they are then. Returns
    /// false with no step, or when music-core refused it.
    @discardableResult
    func stepPhraseEdit(redo: Bool) async -> Bool {
        guard let piece else { return false }
        let done = await selectionModel.stepPhrases(in: piece.id, redo: redo)
        await drawPhraseMarks()
        return done
    }

    /// The signs drawn as the phrases are now, and the selection's band with the phrase it is or is a part of (whose
    /// letters show); the selection itself stays as it is.
    func drawPhraseMarks() async {
        await scorePage.send(.phraseMarks, phraseMarks)
        await showSelection()
    }

    /// Where «Разделить здесь» would set a part's boundary, shown dashed on the sheet; nil takes the line away.
    func showPhraseSplit(at tick: Double?) {
        Task { await scorePage.send(.phraseSplit, ["tick": tick.map { $0 as Any } ?? NSNull()]) }
    }
}
