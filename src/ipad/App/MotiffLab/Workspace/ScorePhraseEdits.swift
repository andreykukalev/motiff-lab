import Foundation

/// The musician's phrases edited on the score (decision record 0043): a mark dragged and let go on a note moves its
/// boundary there (music-core snaps it); a phrase selected whole, a boundary taken away, a phrase started at the
/// selection's first note. Each edit is one step of the phrases' own Undo and Redo (SelectionModel's), never ⌘Z's (Andrei,
/// 2026-11-20). Nothing here changes the selection by itself; «Вся фраза» takes a selection inside a phrase out to it.
extension ScoreController {
    /// The player's beats with their bar and beat, handed in with the beat lines once the sound has loaded: a dragged mark's
    /// caption writes them, so the marks are drawn again with them when they change.
    func setBarBeats(_ places: BarBeats) {
        guard places != barBeats else { return }
        barBeats = places
        Task { await drawPhraseMarks() }
    }

    /// A phrase selected whole, as a tap on its number selects it.
    func selectPhrase(_ unit: PhraseUnit) {
        pickPhrase(unit.number)
    }

    /// «Начать фразу здесь»: a boundary at the selection's first note, where the phrase before ends and the next starts.
    func startPhrase() {
        guard let selection = selectionModel.selection else { return }
        editPhrases("{\"start\": \(Int(selection.onset))}")
    }

    /// «Вся фраза» in the selection menu: a selection inside a phrase taken out to the whole phrase, one step of its history.
    func selectWholePhrase() {
        guard let unit = selectionModel.phrases?.unit(enclosing: selectionModel.selection) else { return }
        Task { await select(unit.selectableOnset, unit.selectableEnd) }
    }

    /// A phrase's mark dragged from its start (`from`) and let go on the note at `to`: the boundary moves there.
    func movePhrase(from: Double, to: Double) {
        editPhrases("{\"move\": {\"from\": \(Int(from)), \"to\": \(Int(to))}}")
    }

    /// «Убрать границу»: the phrase joins the one before it (the first phrase starts with the piece: nothing to take away).
    func removeBoundary(_ unit: PhraseUnit) {
        editPhrases("{\"remove\": \(Int(unit.onset))}")
    }

    /// Undo (`redo` false) or Redo of the last edit of the phrases; the marks drawn again as they are then.
    func stepPhraseEdit(redo: Bool) {
        guard let piece else { return }
        Task {
            _ = await selectionModel.stepPhrases(in: piece.id, redo: redo)
            await drawPhraseMarks()
        }
    }

    /// The marks drawn as the phrases are now, and the selection's band with the phrase it is (whose number is cobalt); the
    /// selection itself stays as it is.
    func drawPhraseMarks() async {
        await scorePage.send(.phraseMarks, phraseMarks)
        await showSelection()
    }

    /// An edit of the boundaries through music-core, the marks drawn again after it, also when it was refused (the mark
    /// the page lifted stands where it is).
    private func editPhrases(_ request: String) {
        guard let piece else { return }
        Task {
            _ = await selectionModel.editPhrases(in: piece.id, request)
            await drawPhraseMarks()
        }
    }
}
