import Combine

/// «Ритм двух рук» in the window «Падающие ноты» (brief 4.4.13; canvas IN-10): music-core's `rhythm.hands` of the chosen
/// place while it repeats, else of the bars from the sound's line on, as many as a place may hold, read again once the
/// line leaves them. It owns which stretch that is and tells the lanes' page what to draw (RollRhythmStrip).
@MainActor
final class PolkaHandsRhythm {
    private let piece: OpenPiece
    private let player: Player
    private let text: UIText
    private let strip: RollRhythmStrip
    /// The place that repeats; nil: the stretch follows the sound's line.
    private var place: Range<Double>?
    /// The stretch shown or being read; nil while the rhythm is not shown.
    private var stretch: Range<Double>?
    /// Told whether the app worked out the hands of the stretch shown.
    private var inferred: (Bool) -> Void = { _ in }
    private var following: AnyCancellable?

    init(piece: OpenPiece, player: Player, roll: RollController, text: UIText) {
        self.piece = piece
        self.player = player
        self.text = text
        strip = RollRhythmStrip(roll: roll)
    }

    /// Follows the sound's line. Once, with the session's own wiring.
    func wire() {
        following = player.$tick.removeDuplicates().sink { [weak self] tick in self?.follow(tick) }
    }

    /// The rhythm of `place`, or from the sound's line on; `inferred` is told whose hands they are.
    func show(_ place: Range<Double>?, inferred: @escaping (Bool) -> Void) {
        self.inferred = inferred
        self.place = place
        read(place ?? Self.stretch(from: player.tick, beats: player.barBeats))
    }

    func hide() {
        stretch = nil
        strip.show(nil)
    }

    /// The bars from the one `tick` is in, as many as a place may hold; nil before the beats are read.
    nonisolated static func stretch(from tick: Double, beats: BarBeats) -> Range<Double>? {
        guard let first = beats.at(tick)?.bar ?? beats.bars.first?.number, let last = beats.bars.last?.number else { return nil }
        return beats.span(bars: first...max(first, min(first + ScoreSelection.mostBars - 1, last)))
    }

    /// The sound's line is at `tick`: past the piece's end it leaves nothing.
    private func follow(_ tick: Double) {
        guard place == nil, let stretch, !stretch.contains(tick), let whole = player.barBeats.whole, whole.contains(tick) else { return }
        read(Self.stretch(from: tick, beats: player.barBeats))
    }

    private func read(_ asked: Range<Double>?) {
        guard let asked, asked != stretch else { return }
        stretch = asked
        Task {
            let hands = await PieceCore(piece: piece.id).rhythmHands(of: asked).value
            // Another stretch or none while music-core answered: the newer call shows its own.
            guard stretch == asked else { return }
            // No answer: asked again the next time it is shown.
            if hands == nil { stretch = nil }
            inferred(hands?.inferred ?? player.handsHeld.inferred)
            strip.show(hands, words: text[place == nil ? "polkaPiece.lanes.hands" : "polkaPiece.lanes.strip"])
        }
    }
}
