import SwiftUI

/// The guitar draft from the score (v1.9 и-4, ADR 0038 section 8; UX «Гитара в приложении», «Черновики»): «Сохранить для
/// гитары» in «Инструмент» and «Поставить сюда» on a tablature note's card make or change the piece's guitar draft through
/// Sources (`SourcesController.saveForGuitar`, `placeGuitarNote`, `placeGuitarNoteFromPiece`), then show it as every
/// draft is shown, on its own screen over the piece (`showDraft`). Pro, as the version plan's decision 2 says.
extension ScoreWorkspace {
    /// «Сохранить для гитары»: the guitar draft of the version shown, opened; why not, on the score's problem line.
    func saveForGuitar(show: (ScoreScreenContent.ShownView) -> Void) async {
        guard let play = score.guitar.allowed.play else { return }
        guard let draft = await sources.saveForGuitar(play, semitones: score.keyModel.shown) else {
            // A tap not sent while another step runs says nothing (`refused`).
            if sources.refused(false) { score.showProblem(sources.status) }
            return
        }
        await showDraft(draft, show: show)
    }

    /// «Поставить сюда» on the piece's own guitar view: the note `note` at `place` in the latest guitar draft of the version
    /// shown (`version`), else in a new one of `play`, opened with the toast that says which and undoes the step.
    func placeInGuitarDraft(_ note: String, at place: GuitarViewAnswer.Position, play: GuitarPlay, version: GuitarDraftVersion, show: (ScoreScreenContent.ShownView) -> Void) async {
        guard let draft = await sources.placeGuitarNoteFromPiece(note, at: place, play: play, version: version, semitones: score.keyModel.shown) else {
            if sources.refused(false) { score.showProblem(sources.status) }
            return
        }
        await showDraft(draft, show: show)
    }
}

/// The screen's part: what «Сохранить для гитары» and «Поставить сюда» do where they are tapped.
extension ScoreScreenContent {
    /// «Сохранить для гитары» (Pro): without it, the menu says why (`refuseWithoutPro`).
    func saveForGuitar() {
        guard guitar.pro else { return guitar.refuseWithoutPro() }
        Task { await workspace.saveForGuitar { switchShown(to: $0) } }
    }

    /// «Поставить сюда» on a tablature note's card (Pro, weighed here too; the card offers it only then): on a guitar draft's view a step of
    /// that draft, the view opening again in its place with the step's toast; on the piece's own guitar view a step of
    /// the latest draft of the version shown, else of a new one, opened. The card goes either way.
    func guitarPlacing(_ note: GuitarViewAnswer.Note, at place: GuitarViewAnswer.Position) {
        guard guitar.pro else { return guitar.refuseWithoutPro() }
        guitar.closeCard()
        if let draft = guitar.draft, let owner = pieceUnder {
            Task {
                let taken = await owner.placeGuitarNote(note.id, at: place, of: draft)
                guard taken else {
                    if owner.refused(taken) { score.showProblem(owner.status) }
                    return
                }
                await owner.reopening { await reopen?(.tick(note.onset)) }
            }
        } else if guitar.draft == nil, let play = guitar.allowed.play, let version = guitar.version {
            Task { await workspace.placeInGuitarDraft(note.id, at: place, play: play, version: version) { switchShown(to: $0) } }
        }
    }
}
