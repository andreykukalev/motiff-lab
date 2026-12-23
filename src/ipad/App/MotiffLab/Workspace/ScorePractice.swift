import Foundation

/// A passage practised on the score: the selection just made played by the playback model («↻ Место» on a draft's view), and
/// the bars an answer names ringed.
extension ScoreController {
    /// The selection just made played by the playback model from its start: round and round with Цикл on (`looped`), or
    /// once with it off. Changes the player's selection, Цикл and transport.
    func playSelection(looped: Bool, on player: Player) {
        player.hold(selection: focusModel.playRange?.range)
        if player.cycle != looped { player.apply(.cycle) }
        if player.state == .stopped { player.apply(.press) }
    }

    /// A place an answer names, tapped (Andrei's answer 3 to the Assistant links): its bars ringed on the page and brought
    /// into view, as a fact's place chosen in Insights is (`highlight`), the selection left as it is.
    func ring(bars: ClosedRange<Int>, beats: BarBeats) {
        guard let span = beats.span(bars: bars) else { return }
        highlight([Fact.Place(label: "", onset: span.lowerBound, end: span.upperBound, noteIds: [])], scroll: true)
    }
}
