import Combine
import SwiftUI

/// The shelf's playing (canvas B-62 to B-65, C-04, C-05, B-105; kit rules, «Компоненты и состояния» and «Курсор звука,
/// место и что звучит»): «Повтор» (the playback model's Цикл), «Такт до места» (what sounds: the place with the bar before
/// it, `sounding`), «Добавить такт N» (one bar more at the place's end, `growth`), the neighbouring own phrases, the ramp
/// (TempoSetting, TempoRamp), and the notices that tell what changed. The player and the score own every state here but
/// the lead bar's switch; this only asks them and tells the musician.
extension PolkaPieceSession {
    /// What follows the ramp. Once, from `wire`.
    func wirePlaying() {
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

    // MARK: - Repeat and what sounds

    /// «Повтор»: the place loops, or plays once and stops at its end.
    func toggleRepeat() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        player.apply(.cycle)
    }

    /// «Такт до места» on or off (brief 4.4.3): the place stays as it is and what sounds gains or loses the bar before it;
    /// the cursor follows as for an edge moved, kept where it is inside what sounds, else at its start, playing on
    /// (E-leadbar-2). Changes the player's loop and position.
    func toggleLeadBar() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        leadBar.toggle()
        player.apply(.select(whatSounds, .edge))
        syncPlayheads()
    }

    /// What sounds now: the place as Play takes it, with the bar before it while «Такт до места» is on.
    var whatSounds: Range<Double>? {
        sounding(score.focusModel.playRange?.range)
    }

    /// What sounds of the place's play `range`: with «Такт до места» on, the bar before the place's first bar too.
    func sounding(_ range: Range<Double>?) -> Range<Double>? {
        Self.sounding(range, firstBar: score.selectionModel.selection?.firstBar, lead: leadBar, beats: player.barBeats)
    }

    /// What sounds (kit «Курсор звука, место и что звучит», brief 4.4.3): a place's `range`, and with `lead` the bar before
    /// its `firstBar` as well, from that whole bar's start (E-leadbar-3), so each lap passes it into the place; the place
    /// itself is unchanged.
    /// The place alone where there is no bar before it (`leadBar`) or the beats do not hold it. nil with no place.
    nonisolated static func sounding(_ range: Range<Double>?, firstBar: Int?, lead: Bool, beats: BarBeats) -> Range<Double>? {
        guard let range, lead, let firstBar, let bar = leadBar(before: firstBar, in: beats),
              let start = beats.span(bars: bar...bar)?.lowerBound, start < range.lowerBound else { return range }
        return start..<range.upperBound
    }

    /// The bar «Такт до места» sounds before a place that starts in bar `first`: the one before it, the pickup before bar 1
    /// included; nil at the piece's first bar, which has none before it (E-leadbar-1), and before the beats are read.
    nonisolated static func leadBar(before first: Int, in beats: BarBeats) -> Int? {
        guard let opening = beats.marks.first?.place.bar, first > opening else { return nil }
        return first - 1
    }

    // MARK: - Adding a bar

    /// What «Добавить такт» does to a place (brief 4.3.13): adds the bar after it, or it cannot, and why.
    enum Growth: Equatable {
        case adds(Int)
        /// The place ends at the piece's last bar (E-addbar-1).
        case atEnd
        /// The place holds as many bars as a place may (`ScoreSelection.mostBars`, E-addbar-2).
        case longest
    }

    /// «Добавить такт» for the place of bars `place` in a piece whose last bar is `lastBar`: exactly one bar at its end.
    nonisolated static func growth(of place: ClosedRange<Int>, lastBar: Int) -> Growth {
        if place.upperBound >= lastBar { return .atEnd }
        if place.count >= ScoreSelection.mostBars { return .longest }
        return .adds(place.upperBound + 1)
    }

    /// «Добавить такт N» (brief 4.3.13; kit «Полка», C-05): the place's end a bar later, an edge moved, so the cursor stays
    /// where it is inside the place (17.12); the notice tells the place it made, with «Убрать такт N» to take it back
    /// (E-addbar-3).
    /// Changes the place.
    func addBar() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        guard let place = score.selectionModel.selection, let bars = pieceBars,
              case .adds(let bar) = Self.growth(of: place.firstBar...place.lastBar, lastBar: bars.upperBound) else { return }
        Task {
            await score.select(request: ScoreController.barsRequest(place.firstBar, bar))
            tellAdded(bar, to: place)
        }
    }

    /// The place «Добавить такт» made of `place` by adding `bar`, told with the way to take the bar back (`bringBack`, the
    /// step's Undo). Nothing is told when music-core refused it or another place was chosen meanwhile.
    func tellAdded(_ bar: Int, to place: ScoreSelection) {
        guard let now = score.selectionModel.selection, now.firstBar == place.firstBar, now.lastBar == bar else { return }
        let length = text.count("polkaPiece.barCount", now.lastBar - now.firstBar + 1)
        show(Notice(text: text.format("polkaPiece.added", bars(now.firstBar, now.lastBar), length, String(bar)),
                    bringsBack: true, backTitle: text.format("polkaPiece.removeBar", String(bar))))
    }

    // MARK: - The neighbouring own phrases

    /// The musician's own phrase the place is exactly, whose neighbours the arrows go to (brief 4.3.12, 7.23); nil for any
    /// other place, so in stage 1, with no own phrases, there are no arrows.
    var ownPhrase: PhraseUnit? {
        guard let unit = score.selectionModel.phrases?.unit(selected: score.selectionModel.selection), unit.own else { return nil }
        return unit
    }

    /// «Следующая фраза»: the next own phrase; at the last one a notice says so.
    func nextPlace() {
        neighbour(after: true, end: "polkaPiece.atEnd")
    }

    /// «Предыдущая фраза»: the own phrase before; at the first one a notice says so.
    func previousPlace() {
        neighbour(after: false, end: "polkaPiece.atStart")
    }

    /// The own phrase after or before the one chosen becomes the place and the notes go to it (`ScoreController.select`);
    /// with none, the notice `end` says why.
    private func neighbour(after: Bool, end: String) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        guard let unit = ownPhrase, let units = score.selectionModel.phrases?.units.filter(\.own) else { return }
        let next = after ? units.first(where: { $0.number > unit.number }) : units.last(where: { $0.number < unit.number })
        guard let next else {
            show(Notice(text: text[end]))
            return
        }
        Task { await score.select(.span(next.selectableOnset..<next.selectableEnd)) }
    }

    // MARK: - The tempo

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
        parts.append(text.percent(place.tempoPercent))
        if place.hands != .both, player.handsHeld.canSeparate {
            parts.append(text[place.hands == .left ? "polkaPiece.resumed.left" : "polkaPiece.resumed.right"])
        }
        if place.loop, score.selectionModel.selection != nil { parts.append(text["polkaPiece.resumed.repeat"]) }
        show(Notice(text: text.format("polkaPiece.resumed", parts.joined(separator: ", "))))
    }
}
