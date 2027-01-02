import SwiftUI

/// The piece screen's life (docs/v20-kept-layer.md, «UI, deleted at the cutover, and what they leave behind»: the new
/// screen re-homes the resume point and saving from the old screen's ScoreWorkspaceLife, which goes at the cutover): the
/// sound loaded and the musician back where they stopped as it opens (PolkaPieceAsLeft); the resume point
/// (PolkaPieceResume) followed from there, and kept as the app is left and as the screen goes. Every change of the piece is
/// written to its file as it is made (PieceFileKeeper). Music-core runs off the main thread (`MusicCore.run`).
extension PolkaPieceSession {
    /// The callbacks, the sound and the model, then back where the musician stopped, then, for a piece opened from a
    /// label, the label's place (`walk`), as a new place over the one it was left at; one that opens at a bar of its own has the
    /// cursor there. The screen's `.task`; once, though SwiftUI runs it again when the screen comes back into view.
    func appeared(at walk: PolkaLabelWalk? = nil) async {
        guard !wired else { return }
        wire()
        await player.load(piece: piece.id, key: piece.own?.id)
        applyModel()
        await offers.asLeft.resume(landed: piece.landing != nil)
        if let tick = piece.landing?.tick { player.apply(.place(tick)) }
        score.rest.arrived()
        offers.asLeft.point.follow { [weak self] in self?.leavingNow() }
        tools.window.falling.prepare()
        // One hint at a time (brief 4.2.14): beside the observation the pencil's line waits for the next opening.
        var observed = false
        if walk == nil { observed = await offers.observation.offer() }
        if !observed { phrases.offerPencilHint() }
        await labels.read()
        await phrases.bookmarks.kept.load(piece: piece.id)
        if let walk { await labels.arrive(at: walk) }
        await PolkaPieceAssistant(self).loadConversations()
    }

    /// The same for notes only shown over the piece's own (PolkaOtherNotes): the sound and the cursor, and nothing the piece keeps.
    func appearedShown() async {
        guard !wired else { return }
        wire()
        await player.load(piece: piece.id)
        applyModel()
        if let tick = piece.landing?.tick { player.apply(.place(tick)) }
        tools.window.falling.prepare()
    }

    /// The screen goes: the sound stops, the last stroke, the open note, the resume point and a draft's removal are kept and the project file is written (no file for a piece
    /// deleted from its details while on the screen, `PieceFileKeeper.discard`), then `saved` is told the file. The library's
    /// cards are on the screen before the file is written, so it reads the piece's card again then (B1 of the 1.22 check).
    /// A piece another took the screen from is closed already, its file written before that (`ClosedPieces.close`).
    /// `keeping`: what else of the piece ends before its file is written (its PDF's stylus).
    func disappeared(keeping: @escaping @MainActor () async -> Void = {}, saved: @escaping @MainActor (URL) -> Void) {
        let point = offers.asLeft.point
        if !piece.shownOnly { point.leave(leavingNow()) }
        Metronome.shared.stop()
        tools.takes.leave()
        tools.drafts.leave()
        tools.assistant.desk.leave()
        player.shutdown()
        score.marksModel.desk.close()
        score.lines.leave()
        let id = piece.id
        let file = piece.file
        // Held until the last stroke is kept: the pen and the page are the score's.
        let score = score, drafts = tools.drafts
        Task {
            await score.penModel.keepLast()
            await score.marksModel.desk.keepLast()
            await keeping()
            await point.allKept()
            await drafts.keepLast()
            guard let file else { return }
            if ClosedPieces.take(id) {
                // Its closing may still be writing the file.
                await PieceFileKeeper.shared.settled(id)
            } else {
                guard (try? await ProjectFiles.save(piece: id, to: file)) != nil else { return }
            }
            saved(file)
        }
    }

    /// A recording of the piece, its PDF or a draft covers the notes, or they show again (nil; the screen, by what the piece's
    /// materials show, or the drafts). Covered, their sound stops: a recording has its own, one sound at a time, and a PDF has none
    /// (Andrei, 26.12). Hidden notes show again (brief 4.9.1), a take stops, and the page gives the keyboard's keys up
    /// (`ScoreController.cover`); shown again, the page takes the keys back and nothing starts to sound by
    /// itself.
    func coverNotes(_ cover: ScoreController.Cover?) {
        if cover != nil {
            stopSound()
            PolkaPencil(self).putAway()
            tools.endForCover()
        }
        score.cover = cover
    }

    /// «Вид страницы» for the screen's shape and the room a panel leaves; sight-reading turns the pages one at a time, whatever was chosen, as its cover
    /// turns them by a tap or a swipe; over the falling notes they are one sheet, two lines of it in view (`PolkaFallHeight`).
    func showPageView(landscape: Bool, beside: Bool, atSight: Bool = false) {
        var shown = PageViewModel.shared.settings.shown(landscape: landscape, beside: beside, atSight: atSight)
        tools.window.height.landscape = landscape
        if tools.window.seen != nil, !atSight { (shown.turning, shown.size, shown.fall) = (.scroll, .width, landscape ? .wide : .tall) }
        score.showPageView(shown)
    }

    /// The notes' sound stops where it is; the place, the tempo and the repeat stay.
    func stopSound() {
        if player.state != .stopped { player.apply(.press) }
    }

    /// The chosen place's notes from its start, after a take («Сравнить со звуком нот»): the cursor goes to the start
    /// of what sounds, or to `tick`, and Play is pressed. Nothing while the sound waits or already plays.
    func playPlaceFromStart(from tick: Double? = nil) {
        guard soundWaits == nil, player.state == .stopped, let start = tick ?? whatSounds?.lowerBound else { return }
        player.apply(.place(start))
        player.apply(.press, counted: false)
    }

    /// The app is no longer the active one (in a window it may stay in view and be closed from there) or has left the
    /// screen: where the musician is is kept, and iPadOS gives the time to write every change made.
    func scenePhaseChanged(_ phase: ScenePhase) {
        guard phase != .active else { return }
        if phase == .background { tools.takes.leave() }
        let id = piece.id
        BackgroundTime.run {
            await PieceFileKeeper.shared.settled(id)
        }
    }

    /// Where the musician is now, to keep as the place the piece was left at; nil while the piece still opens
    /// (`PolkaPieceAsLeft.leaving`) and while the place is one a label's walk came to, which does not change where the piece
    /// was left (kit «Метки приёмов»; brief 4.11.11).
    func leavingNow() -> ResumePlace.Now? {
        guard !labels.walking, var now = offers.asLeft.leaving else { return nil }
        // The line a tool took by itself is no place of theirs, and its repeat came with it (PolkaToolsLine).
        if let place = score.selectionModel.selection, score.selectionModel.took(place) { (now.passage, now.loop) = (nil, false) }
        return now
    }
}
