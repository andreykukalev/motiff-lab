import Combine

/// «Ритм двух рук» in the panel «Падающие ноты» (brief 4.4.13; canvas IN-10): music-core's `rhythm.hands` of the chosen
/// place, with the bars before it, which may have led into it, and while the cursor is outside it or none is chosen of the bars round the cursor, read
/// again before the strip comes to their end. It owns which stretch that is and tells the lanes' page what to draw (RollRhythmStrip).
@MainActor
final class PolkaHandsRhythm {
    private let piece: OpenPiece
    private let player: Player
    private let text: UIText
    private let strip: RollRhythmStrip
    /// Whether it shows the rhythm.
    private var shows = false
    /// The place chosen; nil: none.
    private var place: Range<Double>?
    /// Where the strip stands while the cursor is scrolled out of sight; nil: at the cursor.
    private var looked: Double?
    /// The stretch shown or being read; nil while the rhythm is not shown.
    private var stretch: Range<Double>?
    /// Whether that stretch is the place's.
    private var ofPlace = false
    /// Told whether the app worked out the hands of the stretch shown.
    private var inferred: (Bool) -> Void = { _ in }
    private var following: AnyCancellable?

    init(piece: OpenPiece, player: Player, roll: RollController, text: UIText) {
        self.piece = piece
        self.player = player
        self.text = text
        strip = RollRhythmStrip(roll: roll)
    }

    /// Follows the sound's line and the stretch that sounds. Once, with the session's own wiring.
    func wire() {
        following = player.$tick.removeDuplicates().combineLatest(player.$selection.removeDuplicates()).sink { [weak self] tick, sounding in
            self?.follow(tick, sounding)
        }
    }

    /// The rhythm of `place`, or round the sound's line; `inferred` is told whose hands they are.
    func show(_ place: Range<Double>?, inferred: @escaping (Bool) -> Void) {
        self.inferred = inferred
        self.place = place
        shows = true
        follow(player.tick, player.selection)
    }

    /// The strip stands at `tick`, the cursor being out of sight; nil: at the cursor.
    func look(at tick: Double?) {
        looked = tick
        follow(player.tick, player.selection)
    }

    func hide() {
        shows = false
        stretch = nil
        strip.show(nil)
    }

    /// How many bars before the cursor's are read with it.
    private nonisolated static let behind = ScoreSelection.mostBars / 2 / 2

    /// A place with the bars before it that the strip may still show as the sound comes into it from there.
    nonisolated static func stretch(of place: Range<Double>, beats: BarBeats) -> Range<Double> {
        min(bars(round: place.lowerBound, before: behind, after: 0, beats: beats)?.lowerBound ?? place.lowerBound, place.lowerBound)..<place.upperBound
    }

    /// The bars round the one `tick` is in, as many as a place may hold; nil before the beats are read.
    nonisolated static func stretch(round tick: Double, beats: BarBeats) -> Range<Double>? {
        bars(round: tick, before: behind, after: ScoreSelection.mostBars - behind - 1, beats: beats)
    }

    /// Whether `stretch` has the bars the strip reaches with the line at `tick`.
    nonisolated static func reaches(_ stretch: Range<Double>, round tick: Double, beats: BarBeats) -> Bool {
        guard let seen = bars(round: tick, before: behind / 2, after: ScoreSelection.mostBars / 2, beats: beats) else { return true }
        return stretch.lowerBound <= seen.lowerBound && seen.upperBound <= stretch.upperBound
    }

    private nonisolated static func bars(round tick: Double, before: Int, after: Int, beats: BarBeats) -> Range<Double>? {
        guard let first = beats.bars.first?.number, let last = beats.bars.last?.number, first <= last else { return nil }
        let bar = beats.at(tick)?.bar ?? first
        return beats.span(bars: max(first, bar - before)...min(last, bar + after))
    }

    /// The sound's line is at `heard`, unless the strip stands elsewhere, and `sounding` is the stretch of a place as it sounds: past the piece's end it leaves nothing.
    private func follow(_ heard: Double, _ sounding: Range<Double>?) {
        guard shows else { return }
        let tick = looked ?? heard
        if let place {
            let whole = sounding ?? place
            if whole.contains(tick) || tick == whole.upperBound { return read(Self.stretch(of: whole, beats: player.barBeats), ofPlace: true) }
        }
        let beats = player.barBeats
        guard stretch == nil || beats.whole?.contains(tick) == true else { return }
        if let stretch, !ofPlace, Self.reaches(stretch, round: tick, beats: beats) { return }
        read(Self.stretch(round: tick, beats: beats), ofPlace: false)
    }

    private func read(_ asked: Range<Double>?, ofPlace: Bool) {
        guard let asked, asked != stretch || ofPlace != self.ofPlace else { return }
        stretch = asked
        self.ofPlace = ofPlace
        Task {
            let hands = await PieceCore(piece: piece.id).rhythmHands(of: asked).value
            // Another stretch or none while music-core answered: the newer call shows its own.
            guard stretch == asked else { return }
            // No answer: asked again the next time it is shown.
            if hands == nil { stretch = nil }
            inferred(hands?.inferred ?? player.handsHeld.inferred)
            strip.show(hands, words: RollRhythmWords(strip: text[place == nil ? "polkaPiece.lanes.hands" : "polkaPiece.lanes.strip"],
                                                     right: text["polkaPiece.lanes.hand.right"], left: text["polkaPiece.lanes.hand.left"]))
        }
    }
}
