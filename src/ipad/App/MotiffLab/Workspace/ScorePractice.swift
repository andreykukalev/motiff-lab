import Foundation

/// A passage practised on the score: the selection just made played by the playback model, which «↻ Место» on a draft's
/// view and the assistant's practice action (v1.2, `practice.suggest`, `practiseSuggestion`) both use, so there is one way to loop a passage.
extension ScoreController {
    /// The selection just made played by the playback model from its start: round and round with Цикл on (`looped`), or
    /// once with it off. Changes the player's selection, Цикл and transport.
    func playSelection(looped: Bool, on player: Player) {
        player.hold(selection: focusModel.playRange?.range)
        if player.cycle != looped { player.apply(.cycle) }
        if player.state == .stopped { player.apply(.press) }
    }

    /// The assistant's practice action tapped: its bars selected and brought into view, then the tempo and, where the
    /// notes carry both hands, the hand set as a resume point sets them, and the bars played (`playSelection`); nothing
    /// changes when the bars cannot be selected. Changes the selection, the player's tempo, hands, Цикл and transport.
    func practiseSuggestion(_ offer: AssistantPracticeOffer, on player: Player) async {
        await select(request: Self.barsRequest(offer.first, offer.last))
        guard let selection = selectionModel.selection, selection.firstBar == offer.first, selection.lastBar == offer.last else { return }
        player.tempoPercent = offer.tempo
        if player.handsHeld.canSeparate { player.sound.hands = PlayerHands(rawValue: offer.hand) ?? .both }
        await reveal(selection.onset)
        playSelection(looped: offer.loop, on: player)
    }

    /// An answer's «Послушать» (the Assistant links): its bars selected, brought into view and played once at the tempo the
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
