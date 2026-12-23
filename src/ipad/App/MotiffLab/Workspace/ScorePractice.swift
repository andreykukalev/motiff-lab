import Foundation

/// A passage practised on the score: the selection just made played by the playback model, which «↻ Место» on a draft's
/// view and an answer's «Сыграть» both use, so there is one way to play a passage.
extension ScoreController {
    /// The selection just made played by the playback model from its start: round and round with Цикл on (`looped`), or
    /// once with it off. Changes the player's selection, Цикл and transport.
    func playSelection(looped: Bool, on player: Player) {
        player.hold(selection: focusModel.playRange?.range)
        if player.cycle != looped { player.apply(.cycle) }
        if player.state == .stopped { player.apply(.press) }
    }

    /// An answer's «Сыграть 7–8» (`AssistantAnswer.Action.play`): its bars selected, brought into view and played once at the tempo the
    /// player has; nothing changes when the bars cannot be selected. Changes the selection, Цикл and transport.
    func listen(to bars: ClosedRange<Int>, on player: Player) async {
        await select(request: Self.barsRequest(bars.lowerBound, bars.upperBound))
        guard let selection = selectionModel.selection, selection.firstBar == bars.lowerBound, selection.lastBar == bars.upperBound else { return }
        await reveal(selection.onset)
        playSelection(looped: false, on: player)
    }

    /// An answer's «Выделить такты»: its bars selected and brought into view. Changes the selection.
    func selectBars(_ bars: ClosedRange<Int>) async {
        await select(request: Self.barsRequest(bars.lowerBound, bars.upperBound))
        if let selection = selectionModel.selection { await reveal(selection.onset) }
    }

    /// A place an answer names, tapped (Andrei's answer 3 to the Assistant links): its bars ringed on the page and brought
    /// into view, as a fact's place chosen in Insights is (`highlight`), the selection left as it is.
    func ring(bars: ClosedRange<Int>, beats: BarBeats) {
        guard let span = beats.span(bars: bars) else { return }
        highlight([Fact.Place(label: "", onset: span.lowerBound, end: span.upperBound, noteIds: [])], scroll: true)
    }
}
