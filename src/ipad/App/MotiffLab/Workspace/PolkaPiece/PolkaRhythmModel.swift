import Combine

/// The rhythm of the chosen place (2.0 stage 3; brief 4.4.12, 4.4.14; canvas B-41, B-43): the place sounding as its rhythm
/// alone, and the count over its notes. It owns what the musician chose of these and tells the kept layer: the rhythm
/// alone is the player's (`PlayerSound.rhythm`, read as `alone`), and the count, music-core's (`rhythm.count`), read off
/// the main thread, is drawn by the notes' page over the engraving. The two hands' rhythm is a view of the window «Падающие
/// ноты» (PolkaFallingWindow); how the place's rhythm is made is PolkaRhythmFindings'. Both are the place's: with no place
/// nothing here is on, and none is kept when the piece closes.
@MainActor
final class PolkaRhythmModel: ObservableObject {
    /// «Ритм без высоты» on, as the player has it.
    @Published private(set) var alone = false
    /// «Счёт над нотами» on.
    @Published private(set) var counting = false

    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player) {
        self.piece = piece
        self.score = score
        self.player = player
    }

    /// Follows the place and the player. Once, with the session's own wiring.
    func wire() {
        score.focusModel.$playRange.map { $0?.range }.removeDuplicates().sink { [weak self] place in self?.placeChanged(place) }
            .store(in: &following)
        player.$sound.map(\.rhythm).removeDuplicates().assign(to: &$alone)
    }

    // MARK: - What the musician chooses

    /// «Ритм без высоты» on or off: the player sounds the rhythm alone, at once.
    func soundAlone(_ on: Bool) {
        guard on != player.sound.rhythm, !on || score.selectionModel.selection != nil else { return }
        player.sound.rhythm = on
    }

    /// «Счёт над нотами» on or off: the page draws music-core's count over the place, or takes it away.
    func count(_ on: Bool) {
        guard on != counting, !on || score.selectionModel.selection != nil else { return }
        counting = on
        Task { await sendCount() }
    }

    // MARK: - What it follows

    /// The place changed: the count is of the new one; with no place, what was the place's goes.
    private func placeChanged(_ place: Range<Double>?) {
        if place == nil {
            if player.sound.rhythm { player.sound.rhythm = false }
            counting = false
            Task { await sendCount() }
        } else if counting {
            Task { await sendCount() }
        }
    }

    /// What a count would be asked for now.
    private var countAsk: PolkaCountAsk {
        PolkaCountAsk(on: counting, place: score.selectionModel.selection.map { $0.onset..<$0.end })
    }

    private func sendCount() async {
        let asked = countAsk
        var marks: RhythmCountAnswer?
        if asked.on { marks = await PieceCore(piece: piece.id).rhythmCount().value }
        // The count turned off or another place chosen while music-core answered: the newer call draws its own.
        guard asked == countAsk else { return }
        await score.scorePage.send(.count, marks?.argument ?? ["marks": [Any]()])
    }
}

/// What the count over the notes was asked for: on or off, and for which place. Music-core's answer is drawn only
/// while the musician has changed neither (E-large-3): an answer for the place before never stands over the new one.
struct PolkaCountAsk: Equatable {
    let on: Bool
    let place: Range<Double>?
}
