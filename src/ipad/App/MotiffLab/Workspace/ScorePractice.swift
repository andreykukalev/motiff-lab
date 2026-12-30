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

    /// Places an answer names as they are ringed on the page (`highlight`; Andrei's answer 3 to the Assistant links); one that is
    /// not in the notes is left out.
    func rings(_ places: [BarSpan], beats: BarBeats) -> [Fact.Place] {
        places.compactMap(beats.ticks(of:)).map { Fact.Place(label: "", onset: $0.lowerBound, end: $0.upperBound, noteIds: []) }
    }
}
