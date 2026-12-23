import Combine
import SwiftUI

/// The shelf's playing (canvas B-62 to B-65, C-04, C-05, B-105; kit rules, «Компоненты и состояния» and «Курсор звука,
/// место и что звучит»): «Повтор» (the playback model's Цикл), «+1 перед местом» (what sounds: the place with the bar before
/// it, `sounding`), «+1 после места» (one bar more at the place's end, `growth`), the neighbouring own phrases, the ramp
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

    /// What sounds now: the place as Play takes it, with the bar before it while «+1 перед местом» is on.
    var whatSounds: Range<Double>? {
        sounding(score.focusModel.playRange?.range)
    }

    /// What sounds of the place's play `range`: with «+1 перед местом» on, the bar before the place's first bar too.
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

    /// The bar «+1 перед местом» sounds before a place that starts in bar `first`: the one before it, the pickup before bar 1
    /// included; nil at the piece's first bar, which has none before it (E-leadbar-1), and before the beats are read.
    nonisolated static func leadBar(before first: Int, in beats: BarBeats) -> Int? {
        guard let opening = beats.marks.first?.place.bar, first > opening else { return nil }
        return first - 1
    }

    // MARK: - Adding a bar

    /// What «+1 после места» does to a place (brief 4.3.13): adds the bar after it, or it cannot, and why.
    enum Growth: Equatable {
        case adds(Int)
        /// The place ends at the piece's last bar (E-addbar-1).
        case atEnd
        /// The place holds as many bars as a place may (`ScoreSelection.mostBars`, E-addbar-2).
        case longest
    }

    /// «+1 после места» for `place` in the piece of these `beats`: one bar at its end, or the rest of the piece's last bar
    /// for a place that ends inside it (E-addbar-5); nil before the beats are read.
    nonisolated static func growth(of place: ScoreSelection, beats: BarBeats) -> Growth? {
        guard let last = beats.bars.last else { return nil }
        if place.end >= last.end { return .atEnd }
        if place.lastBar >= last.number { return .adds(last.number) }
        if place.lastBar - place.firstBar + 1 >= ScoreSelection.mostBars { return .longest }
        return .adds(place.lastBar + 1)
    }

    /// `place` with bar `bar` added: from its own start, inside a bar too, to the end of that bar.
    nonisolated static func grown(_ place: ScoreSelection, by bar: Int, beats: BarBeats) -> Range<Double> {
        place.onset..<max(beats.span(bars: bar...bar)?.upperBound ?? place.end, place.end)
    }

    /// «+1 после места» (brief 4.3.13; kit «Полка», C-05): the place's end a bar later, an edge moved, so the cursor stays
    /// where it is inside the place (17.12); the notice tells the place it made, with «Убрать такт N» to take it back
    /// (E-addbar-3). A press while music-core has not answered the one before does nothing (`addingBar`).
    /// Changes the place.
    func addBar() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        guard !addingBar, let place = score.selectionModel.selection,
              case .adds(let bar)? = Self.growth(of: place, beats: player.barBeats) else { return }
        let grown = Self.grown(place, by: bar, beats: player.barBeats)
        addingBar = true
        Task {
            await score.select(grown.lowerBound, grown.upperBound)
            addingBar = false
            tellAdded(bar, to: place)
        }
    }

    /// The place «+1 после места» made of `place` by adding `bar`, told with the way to take the bar back (`bringBack`, the
    /// step's Undo), which goes once the place is another (`Notice.made`, E-addbar-4). Nothing is told when music-core
    /// refused it or another place was chosen meanwhile.
    func tellAdded(_ bar: Int, to place: ScoreSelection) {
        guard let now = score.selectionModel.selection, now.onset == place.onset, now.end > place.end, now.lastBar == bar else { return }
        var told = placeWords.added(bar, place: address(of: now))
        told.made = now.onset..<now.end
        show(told)
    }

    // MARK: - The neighbouring own phrases

    /// The musician's own phrases, each as the span that selects it, which the shelf's arrows go between (brief 4.3.12,
    /// 7.23): as music-core answers them (decision record 0043); none until the musician sets some.
    var ownPhrases: [Range<Double>] {
        (score.selectionModel.phrases?.units ?? []).map { $0.selectableOnset..<$0.selectableEnd }
    }

    /// «Следующая фраза»: the next own phrase becomes the place; at the last one a notice says so.
    func nextPlace() {
        chooseNeighbour(after: true)
    }

    /// «Предыдущая фраза»: the own phrase before becomes the place; at the first one a notice says so.
    func previousPlace() {
        chooseNeighbour(after: false)
    }

    /// The own phrase after or before the place (the cursor, with no place) becomes the place, a new place as any other,
    /// so the cursor goes to its start and the notes go to it (`ScoreController.select`); with no own phrases the notice
    /// says «Своих фраз нет», at the last or the first one that it is so. Where the arrow goes is music-core's rule
    /// (`phrases.neighbour`, Andrei's answer 2 of 21.12): by parts only while the place is a part. While the notes are
    /// hidden, or open after a try, the phrase arrives with its notes hidden (`PolkaHiddenNotes.carries`). Changes the
    /// place, or shows a notice.
    private func chooseNeighbour(after: Bool) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        guard !ownPhrases.isEmpty, let piece = score.piece else {
            show(.noOwnPhrases(text))
            return
        }
        let place = score.selectionModel.selection.map { $0.onset..<$0.end }
        let cursor = player.tick
        Task {
            guard let next = await score.selectionModel.neighbour(in: piece.id, of: place, cursor: cursor, after: after) else {
                show(PolkaSessionNotice(text: text[after ? "polkaPiece.lastPhrase" : "polkaPiece.firstPhrase"]))
                return
            }
            // The neighbouring own phrase arrives with its notes hidden while the notes are (brief 4.9.5).
            tools.hiding.carries = tools.hiding.closed.span != nil
            await score.select(.span(next))
            tools.hiding.carries = false
        }
    }

    /// «Повтор» touched with no place (kit rules 108, «Стрелки на полке»; Andrei's answer 2 of 22.12): «Место не
    /// выбрано», with «Выбрать фразу N» only where the cursor stands in an own phrase. Shows a notice.
    func tellNoPlace() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        show(.noPlace(text, phrase: phrases.atCursor.map { (number: $0.unit.number, title: $0.chooseTitle(text)) }))
    }

    /// Why what needs the sound cannot act yet: it is loading, or it could not load.
    var soundWaits: String? {
        if soundFailed { return text["polkaPiece.soundFailed"] }
        return ready ? nil : text["polkaPiece.soundLoading.short"]
    }

    // MARK: - The tempo

    /// «Ускорять по кругу» on (the place loops, the tempo starts at the ramp's start) or off (the tempo stays).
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
        show(PolkaSessionNotice(text: text.format("polkaPiece.rampReached", String(step.pace)), detail: text["polkaPiece.rampReached.more"]))
    }

    /// The ramp ended other than by its switch (the tempo set by hand, another place, the repeat off): a notice says so.
    private func rampEnded() {
        guard !rampTurnedOff else {
            rampTurnedOff = false
            return
        }
        show(PolkaSessionNotice(text: text.format("polkaPiece.rampStopped", String(player.tempoPercent))))
    }

    // MARK: - Back where the musician stopped

    /// The notice of a resumed visit (B-105): what came back, and that the sound waits for Play.
    func tellResumed(_ place: ResumePlace) {
        var parts = [text.percent(place.tempoPercent)]
        if place.hands != .both, player.handsHeld.canSeparate {
            parts.append(text[place.hands == .left ? "polkaPiece.resumed.left" : "polkaPiece.resumed.right"])
        }
        if place.loop, score.selectionModel.selection != nil { parts.append(text["polkaPiece.resumed.repeat"]) }
        // The place in numerals, and in words for VoiceOver (kit, «Такты числами»).
        let chosen = score.selectionModel.selection.map { address(of: $0) }
        func more(_ written: (BarSpan) -> String) -> String {
            let listed = (chosen.map { [written($0)] } ?? []) + parts
            return text.format("polkaPiece.resumed.more", listed.joined(separator: ", "))
        }
        show(PolkaSessionNotice(text: text["polkaPiece.resumed"], detail: more(\.text),
                                spoken: [text["polkaPiece.resumed"], more { $0.words(text) }].joined(separator: ". ")))
    }
}
