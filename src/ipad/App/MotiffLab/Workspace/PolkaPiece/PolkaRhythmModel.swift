import Combine

/// The rhythm of the piece (2.0 stage 3; brief 4.4.12, 4.4.14; canvas B-41, B-43, TL-03): the place sounding as its rhythm
/// alone, and the count over the notes. It owns what the musician chose of these and tells the kept layer: the rhythm
/// alone is the player's (`PlayerSound.rhythm`, read as `alone`), and the count, music-core's (`rhythm.count`), read off
/// the main thread, is drawn by the notes' page over the engraving. The two hands' rhythm is a view of the window «Падающие
/// ноты» (PolkaFallingWindow); how the place's rhythm is made is `findings`' (PolkaRhythmFindings). The rhythm
/// alone is the place's and goes with it; the count stands where the musician says (`countAt`), with no place too. Neither is kept
/// when the piece closes.
@MainActor
final class PolkaRhythmModel: ObservableObject {
    /// «Ритм без высоты» on, as the player has it.
    @Published private(set) var alone = false
    /// «Счёт над нотами» on.
    @Published private(set) var counting = false
    /// Where the count stands.
    @Published private(set) var countAt = PolkaShownWhere(rest: .pageTop)
    /// The meter there is not known (a cadenza, notes with none written), so nothing is counted.
    @Published private(set) var noMeter = false

    let findings: PolkaRhythmFindings
    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    private var following: Set<AnyCancellable> = []
    /// What the count on the page was asked for last.
    private var countAsked: PolkaCountAsk?

    init(piece: OpenPiece, score: ScoreController, player: Player) {
        self.piece = piece
        self.score = score
        self.player = player
        findings = PolkaRhythmFindings(piece: piece, score: score, player: player)
    }

    /// Follows the place and the player. Once, with the session's own wiring.
    func wire() {
        findings.alone.wire()
        score.focusModel.$playRange.map { $0 != nil }.removeDuplicates().sink { [weak self] placed in if !placed { self?.soundAlone(false) } }
            .store(in: &following)
        score.selectionModel.$chosenPlace.sink { [weak self] place in self?.placeChanged(place) }.store(in: &following)
        score.renders.tells.sink { [weak self] in self?.countAgain() }.store(in: &following)
        player.$sound.map(\.rhythm).removeDuplicates().assign(to: &$alone)
    }

    // MARK: - What the musician chooses

    /// «Ритм без высоты» on or off: the player sounds the rhythm alone, at once.
    func soundAlone(_ on: Bool) {
        guard on != player.sound.rhythm, !on || score.selectionModel.selection != nil else { return }
        player.sound.rhythm = on
    }

    /// «Счёт над нотами» on or off: the page draws music-core's count, or takes it away.
    func count(_ on: Bool) {
        guard on != counting else { return }
        counting = on
        askCount(over: chosen)
    }

    /// «Начало страницы», «Выбранное» or «Вся пьеса» of the count.
    func count(at stretch: PolkaShownWhere.Stretch) {
        countAt.choose(stretch)
        askCount(over: chosen)
    }

    // MARK: - What it follows

    /// The musician's place changed: the count goes to the new one, and with none back to where it stands then.
    private func placeChanged(_ place: Range<Double>?) {
        if place != nil { countAt.placeChosen() }
        askCount(over: place)
    }

    /// The notes were drawn anew, other ones too: the page is told of the count again, if there is one.
    private func countAgain() {
        guard counting else { return }
        countAsked = nil
        askCount(over: chosen)
    }

    private var chosen: Range<Double>? { score.selectionModel.chosenPlace }

    /// The page told of the count over `place`, or of none, unless that is what it was asked for last.
    private func askCount(over place: Range<Double>?) {
        let asked = PolkaCountAsk(on: counting, at: countAt, place: place)
        guard asked != countAsked, asked.on || countAsked != nil else { return }
        countAsked = asked
        if noMeter { noMeter = false }
        Task { await sendCount(asked) }
    }

    private func sendCount(_ asked: PolkaCountAsk) async {
        var count: RhythmCountAnswer?
        if let stretch = asked.stretch { count = await PieceCore(piece: piece.id).rhythmCount(ofPiece: stretch != .chosen).value }
        // The count turned off or asked for elsewhere while music-core answered: the newer call draws its own.
        guard asked == countAsked else { return }
        if let count, count.noMeter { noMeter = true }
        await score.scorePage.send(.count, count?.argument(top: asked.stretch == .pageTop) ?? ["marks": [Any]()])
    }
}

/// What the count over the notes was asked for: nothing, or where, and for which place. Music-core's answer is drawn only
/// while the musician has changed neither (E-large-3): an answer for the place before never stands over the new one.
struct PolkaCountAsk: Equatable {
    /// Where the count stands; nil while it is off.
    let stretch: PolkaShownWhere.Stretch?
    /// The musician's place, where it is the count's.
    let place: Range<Double>?

    init(on: Bool, at shown: PolkaShownWhere, place: Range<Double>?) {
        stretch = on ? shown.stretch(hasPlace: place != nil) : nil
        self.place = stretch == .chosen ? place : nil
    }

    var on: Bool { stretch != nil }
}
