import SwiftUI

/// How the chosen place's rhythm is made («Как устроен ритм этого места», 2.0 stage 3; brief 4.6.9; canvas B-45): what
/// music-core reads of it (`rhythm.place`), read off the main thread, and the finding whose bars sound as their rhythm
/// alone. It owns both; the ways from a finding are the notes' page («Показать в нотах») and the player («Услышать ритм»,
/// `Player.hearAlone`). The place's, so with no place there is nothing here.
@MainActor
final class PolkaRhythmFindings: ObservableObject {
    /// How the chosen place's rhythm is made, as music-core read it (`read`); nil until it is read for this place.
    @Published private(set) var facts: RhythmPlaceAnswer?
    /// The finding of `facts` whose bars sound as their rhythm alone (`hear`), by its start.
    let alone: PolkaHeardAlone<Double>

    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    /// The place `facts` was read for.
    private var factsOf: Range<Double>?

    init(piece: OpenPiece, score: ScoreController, player: Player) {
        self.piece = piece
        self.score = score
        self.player = player
        alone = PolkaHeardAlone(player: player)
    }

    /// Reads how the chosen place's rhythm is made, off the main thread; what was read for another place goes at once,
    /// and with no place there is none.
    func read() async {
        let place = score.selectionModel.selection.map { $0.onset..<$0.end }
        if place != factsOf {
            facts = nil
            alone.forget()
        }
        factsOf = place
        guard place != nil else { return }
        let read = await PieceCore(piece: piece.id).rhythmPlace().value
        guard factsOf == place else { return }
        facts = read
    }

    /// «Показать в нотах» (brief 4.6.9: from every finding the way to the notes): the pages go to where a finding of the
    /// place's rhythm is. The place stays as it is.
    func showInNotes(_ tick: Double) {
        Task { await score.reveal(tick) }
    }

    /// «Услышать ритм» of a finding (brief 4.6.9 with 4.4.12): the whole bars that hold `span` sound once as their rhythm
    /// alone, of the hand chosen, and stop at their end; pressed again while they sound, it stops them. Starts the sound.
    func hear(_ span: RhythmSpan) {
        var rhythm = player.sound
        rhythm.guitar = nil
        rhythm.rhythm = true
        rhythm.written = true
        let request = rhythm.request
        let core = PieceCore(piece: piece.id)
        alone.press(span.onset, over: Self.wholeBars(span.onset..<span.end, beats: player.barBeats)) {
            await core.playback(request).value.map { [PlaybackScore($0).notes] } ?? []
        }
    }

    /// The whole bars that hold a stretch, as the player's beats have them; the stretch itself where they do not.
    nonisolated static func wholeBars(_ span: Range<Double>, beats: BarBeats) -> Range<Double> {
        guard let first = beats.at(span.lowerBound)?.bar, let last = beats.at(max(span.lowerBound, span.upperBound - 1))?.bar,
              first <= last, let whole = beats.span(bars: first...last) else { return span }
        return whole
    }
}
