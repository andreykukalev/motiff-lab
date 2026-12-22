import SwiftUI

/// The piece screen's life (docs/v20-kept-layer.md, «UI, deleted at the cutover, and what they leave behind»: the new
/// screen re-homes the resume point and saving from the old screen's ScoreWorkspaceLife, which goes at the cutover): the
/// sound loaded and the musician back where they stopped as it opens; the resume point and the project file written as
/// the app leaves the screen and as it goes. Music-core runs off the main thread (`MusicCore.run`).
extension PolkaPieceSession {
    /// The callbacks, the sound and the model, then back where the musician stopped. The screen's `.task`; once, though
    /// SwiftUI runs it again when the screen comes back into view.
    func appeared() async {
        guard !wired else { return }
        wire()
        await player.load(piece: piece.id, key: piece.own?.id)
        applyModel()
        await resume()
        tools.rhythm.prepare()
        // The piece opened: with own phrases the strip is open, for «Продолжить с фразы N» and «С начала», which the
        // phrases' stage puts there (kit «Лист на пюпитре»; Andrei's answer 6 of 21.12).
        if !ownPhrases.isEmpty { strip.take(.pieceOpened) }
    }

    /// The screen goes: the sound stops, the resume point and the project file are written (no file for a piece
    /// deleted from its details while on the screen, `ProjectFiles.discard`), then `saved` is told the file. The library's
    /// cards are on the screen before the file is written, so it reads the piece's card again then (B1 of the 1.22 check).
    func disappeared(saved: @escaping @MainActor (URL) -> Void) {
        let now = resumeNow()
        Metronome.shared.stop()
        tools.takes.leave()
        player.shutdown()
        let id = piece.id
        let file = piece.file
        Task {
            await keepResume(now)
            guard let file, (try? await ProjectFiles.save(piece: id, to: file)) != nil else { return }
            saved(file)
        }
    }

    /// A recording of the piece covers the notes, or they show again (the screen, by what the piece's materials show):
    /// covered, the notes' sound stops, one sound at a time, hidden notes show again (brief 4.9.1), a take stops, and
    /// the page gives the keyboard's keys up
    /// (`ScoreController.covered`, written here alone); shown again, the page takes the keys back and nothing sounds
    /// by itself.
    func coverNotes(_ covered: Bool) {
        if covered {
            stopSound()
            tools.endForCover()
        }
        score.covered = covered
    }

    /// The notes' sound stops where it is; the place, the tempo and the repeat stay.
    func stopSound() {
        if player.state != .stopped { player.apply(.press) }
    }

    /// The chosen place's notes from its start, after a take («Сравнить со звуком нот»): the cursor goes to the start
    /// of what sounds and Play is pressed. Nothing while the sound waits or already plays.
    func playPlaceFromStart() {
        guard soundWaits == nil, player.state == .stopped, let sounds = whatSounds else { return }
        player.apply(.place(sounds.lowerBound))
        play()
    }

    /// The app leaves the screen: the project file is written, so nothing waits for a Save button; back, the iPad's
    /// setting «Only draw with Apple Pencil» may have changed.
    func scenePhaseChanged(_ phase: ScenePhase) {
        if phase == .active { score.applyInput() }
        if phase == .background { tools.takes.leave() }
        guard phase == .background, let file = piece.file else { return }
        let id = piece.id
        let now = resumeNow()
        BackgroundTime.run { [self] in
            await keepResume(now)
            try? await ProjectFiles.save(piece: id, to: file)
        }
    }

    /// Back where the musician stopped (#327): the project's latest resume point, with its place, tempo, hands and repeat,
    /// in «Крупно» when it was left there (brief 4.3.15; `ScoreController.arrive`), and a notice that says so (B-105).
    /// Nothing starts playing.
    private func resume() async {
        guard piece.landing == nil else { return }
        let id = piece.id
        let answer = await MusicCore.run { PieceCore(piece: id).send(.resume) }
        guard let place = ResumePlace(answer: answer) else { return }
        resumeId = place.id
        player.tempoPercent = place.tempoPercent
        if player.handsHeld.canSeparate { player.sound.hands = place.hands }
        await score.arrive(at: place)
        // The place arrived has turned the repeat on (the model's T9); a place left playing once gets it off again.
        if player.selection != nil, player.cycle != place.loop { player.apply(.cycle) }
        tellResumed(place)
    }

    /// Where the musician is now, read before the player stops.
    private func resumeNow() -> ResumePlace.Now {
        ResumePlace.Now(
            passage: score.selectionModel.selection.map { $0.onset..<$0.end },
            tick: player.tick,
            focused: score.focusModel.focused,
            tempoPercent: player.tempoPercent,
            hands: player.sound.hands,
            loop: player.loop != nil
        )
    }

    /// Keeps where the musician is as the project's resume point (`resume.save`), before the project file is written.
    private func keepResume(_ now: ResumePlace.Now) async {
        let id = piece.id
        var at = now.tick
        if now.passage == nil, let shown = await score.tickInView() { at = shown }
        let request = ResumePlace.saveRequest(
            id: resumeId, passage: now.passage, at: at, focused: now.focused, tempoPercent: now.tempoPercent, hands: now.hands, loop: now.loop, now: Date()
        )
        let answer = await MusicCore.run { PieceCore(piece: id).send(.resumeSave, request) }
        if let saved = facadeObject(answer)?["saved"] as? [String: Any], let point = ResumePlace(point: saved) {
            resumeId = point.id
        }
    }
}
