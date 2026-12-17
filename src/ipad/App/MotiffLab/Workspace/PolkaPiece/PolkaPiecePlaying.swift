import Combine
import SwiftUI

/// The shelf's playing (canvas B-62 to B-66, B-105; kit rules, «Компоненты и состояния»): «Повтор» (the playback model's
/// Цикл), «±1 такт» (the place with a bar before and after, once, as the kept «Слушать подряд» plays one place), the
/// neighbouring stretches and «+ дальше» (PolkaPlaceMoves, SelectionNext), the tempo in 1 % steps and the ramp
/// (TempoSetting, TempoRamp), and the notices that tell what changed. The player and the score own every state here; this
/// only asks them and tells the musician.
extension PolkaPieceSession {
    /// What follows the run of «±1 такт» and the ramp. Once, from `wire`.
    func wirePlaying() {
        inTurn.changed = { [weak self] index in self?.around = index != nil }
        inTurn.ended = { [weak self] in self?.giveLoopBack() }
        player.$loop.removeDuplicates().sink { [weak self] loop in
            guard let self else { return }
            inTurn.followed(state: player.state, loop: loop, tick: player.tick)
        }.store(in: &following)
        player.tempo.stepped = { [weak self] step in self?.rampStepped(step) }
        player.tempo.$ramp.map { $0 != nil }.removeDuplicates().dropFirst().sink { [weak self] on in
            if !on { self?.rampEnded() }
        }.store(in: &following)
    }

    /// The piece's first and last bars, as the player's beats number them; nil before the sound has loaded.
    var pieceBars: ClosedRange<Int>? {
        guard let first = player.barBeats.marks.first?.place.bar, let last = player.barBeats.lastBar, first <= last else { return nil }
        return first...last
    }

    // MARK: - Repeat and «±1 такт»

    /// «Повтор»: the place loops, or plays once and stops at its end.
    func toggleRepeat() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        player.apply(.cycle)
    }

    /// «±1 такт»: the place with a bar before and a bar after plays once from its start; pressed while it sounds, the sound
    /// stops and the place loops as before. Changes the player's loop and transport.
    func listenAround() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        if around {
            if player.state == .playing { player.apply(.press) }
            inTurn.stop()
            return
        }
        guard let place = score.selectionModel.selection, let bars = pieceBars,
              let span = player.barBeats.span(bars: PolkaPlaceMoves.around(first: place.firstBar, last: place.lastBar, bars: bars))
        else { return }
        let state = PolkaSpeed.begin(PolkaSpeed.playSound)
        player.$state.first { $0 == .playing }.sink { _ in PolkaSpeed.end(PolkaSpeed.playSound, state) }.store(in: &following)
        inTurn.start([span], on: player)
    }

    /// «±1 такт» heard through or stopped: the player loops the place again, as the model wants it.
    private func giveLoopBack() {
        if score.holdsSelection {
            player.hold(selection: score.focusModel.playRange?.range)
        } else {
            player.setLoop(nil)
        }
    }

    // MARK: - The neighbouring stretches

    /// «Следующая фраза»: the next stretch of the place's length; at the piece's end a notice says so.
    func nextPlace() {
        guard let place = score.selectionModel.selection else { return }
        let next = SelectionNext.steps(selection: place, lastBar: player.barBeats.lastBar, phrases: nil)
        go(to: next.atEnd ? nil : next.steps.first?.target, end: "polkaPiece.atEnd")
    }

    /// «Предыдущая фраза»: the stretch of the place's length before it; at the piece's start a notice says so.
    func previousPlace() {
        guard let place = score.selectionModel.selection, let bars = pieceBars else { return }
        let before = PolkaPlaceMoves.previous(first: place.firstBar, last: place.lastBar, firstBar: bars.lowerBound)
        go(to: before.map { SelectionNext.Target.bars($0.lowerBound, $0.upperBound) }, end: "polkaPiece.atStart")
    }

    /// «+ дальше»: the next stretch of the place's length joined to it; the notice tells the place it made.
    func joinNext() {
        guard let place = score.selectionModel.selection else { return }
        let next = SelectionNext.steps(selection: place, lastBar: player.barBeats.lastBar, phrases: nil)
        go(to: next.atEnd ? nil : next.steps.last?.target, end: "polkaPiece.atEnd") { [weak self] in self?.tellJoined(to: place) }
    }

    /// The place «+ дальше» made of `place`, kept until the place changes (the shelf shows the item chosen, B-64) and
    /// told in a notice. The join takes whole bars, so it is known by them: a join music-core refused leaves the place's
    /// bars as they were, and a place chosen meanwhile is no join; nothing is told here then.
    func tellJoined(to place: ScoreSelection) {
        guard let now = score.selectionModel.selection, now.firstBar == place.firstBar, now.lastBar > place.lastBar else { return }
        joined = now
        show(Notice(text: text.format("polkaPiece.joined", bars(now.firstBar, now.lastBar), bars(place.firstBar, place.lastBar))))
    }

    /// The place goes to `target` and the notes to it (`ScoreController.select`), and `then` runs; with none, the notice
    /// `end` says why. A place music-core refuses (past 32 bars, rests only) keeps the place, its notice the score's.
    private func go(to target: SelectionNext.Target?, end: String, then: @escaping @MainActor () -> Void = {}) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        guard let target else {
            show(Notice(text: text[end]))
            return
        }
        Task {
            await score.select(target)
            then()
        }
    }

    // MARK: - The tempo

    /// The tempo a step slower or faster (`by` percent); a change by hand ends the ramp, which says so.
    func stepTempo(by step: Int) {
        player.tempoPercent += step
    }

    /// «Ускоряться с каждым кругом» on (the place loops, the tempo starts at the ramp's start) or off (the tempo stays).
    func setRamp(_ on: Bool) {
        if on {
            player.startRamp()
        } else {
            rampTurnedOff = true
            player.tempo.endRamp()
        }
    }

    /// A step of the ramp: VoiceOver hears the tempo; the target reached is a notice too.
    private func rampStepped(_ step: TempoRamp.Step) {
        guard step.reached else {
            UIAccessibility.post(notification: .announcement, argument: text.format("polkaPiece.rampStep", String(step.pace)))
            return
        }
        show(Notice(text: text.format("polkaPiece.rampReached", String(step.pace))))
    }

    /// The ramp ended other than by its switch (the tempo set by hand, another place, the repeat off): a notice says so.
    private func rampEnded() {
        guard !rampTurnedOff else {
            rampTurnedOff = false
            return
        }
        show(Notice(text: text.format("polkaPiece.rampStopped", String(player.tempoPercent))))
    }

    // MARK: - Back where the musician stopped

    /// The notice of a resumed visit (B-105): what came back, and that the sound waits for Play.
    func tellResumed(_ place: ResumePlace) {
        var parts: [String] = []
        if let chosen = score.selectionModel.selection { parts.append(bars(chosen.firstBar, chosen.lastBar)) }
        parts.append(text.format("polkaPiece.percent", String(place.tempoPercent)))
        if place.hands != .both, player.handsHeld.canSeparate {
            parts.append(text[place.hands == .left ? "polkaPiece.resumed.left" : "polkaPiece.resumed.right"])
        }
        if place.loop, score.selectionModel.selection != nil { parts.append(text["polkaPiece.resumed.repeat"]) }
        show(Notice(text: text.format("polkaPiece.resumed", parts.joined(separator: ", "))))
    }
}
