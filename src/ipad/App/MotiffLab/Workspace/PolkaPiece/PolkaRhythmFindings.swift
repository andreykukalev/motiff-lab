import Combine
import SwiftUI

/// How the chosen place's rhythm is made («Как устроен ритм этого места», 2.0 stage 3; brief 4.6.9; canvas B-45): what
/// music-core reads of it (`rhythm.place`), read off the main thread, and the finding whose bars sound as their rhythm
/// alone. It owns both; the ways from a finding are the notes' page («Показать в нотах») and the player («Услышать ритм»,
/// `Player.hearAlone`). The place's, so with no place there is nothing here.
@MainActor
final class PolkaRhythmFindings: ObservableObject {
    /// How the chosen place's rhythm is made, as music-core read it (`read`); nil until it is read for this place.
    @Published private(set) var facts: RhythmPlaceAnswer?
    /// The finding of `facts` whose bars sound as their rhythm alone now (`hear`), by its start; nil while none does.
    @Published private(set) var hearing: Double?

    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    /// The place `facts` was read for.
    private var factsOf: Range<Double>?
    /// The finding whose sound music-core is being asked for (`hear`), by its start; nil while none is.
    private var asking: Double?
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player) {
        self.piece = piece
        self.score = score
        self.player = player
    }

    /// Follows the player for the end of a finding's sound. Once, from PolkaPieceTools' `wire`.
    func wire() {
        // A finding's bars ended or were stopped: after the player has its new state, the place's sound comes back.
        player.$state.removeDuplicates().filter { $0 == .stopped }
            .sink { [weak self] _ in Task { [weak self] in self?.endHearing(stopped: true) } }.store(in: &following)
        // Another owner took the player's loop (a new place, the repeat): the finding sounds no more.
        player.$hearingAlone.removeDuplicates().filter { !$0 }
            .sink { [weak self] _ in Task { [weak self] in self?.endHearing(stopped: false) } }.store(in: &following)
    }

    /// Reads how the chosen place's rhythm is made, off the main thread; what was read for another place goes at once,
    /// and with no place there is none.
    func read() async {
        let place = score.selectionModel.selection.map { $0.onset..<$0.end }
        if place != factsOf {
            facts = nil
            asking = nil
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
    /// alone, of the hand chosen, and stop at their end; pressed again while they sound, it stops them. They sound in the
    /// piece's place (`Player.hearAlone`), so the place and its repeat are as they were once they end (`endHearing`).
    /// Starts the sound.
    func hear(_ span: RhythmSpan) {
        if hearing == span.onset {
            player.stopAlone()
            return
        }
        // A second touch while music-core answers the first starts nothing again.
        guard asking != span.onset else { return }
        asking = span.onset
        let place = factsOf
        let bars = Self.wholeBars(span.onset..<span.end, beats: player.barBeats)
        var alone = player.sound
        alone.guitar = nil
        alone.rhythm = true
        let request = alone.request
        Task {
            let sound = await PieceCore(piece: piece.id).playback(request).value.map(PlaybackScore.init)
            // Another finding asked for, or another place chosen, while music-core answered: these bars do not sound.
            guard asking == span.onset else { return }
            asking = nil
            guard place == factsOf, let notes = sound?.notes.filter({ bars.contains($0.onset) }), !notes.isEmpty else { return }
            hearing = span.onset
            player.hearAlone(notes, over: bars)
        }
    }

    /// The whole bars that hold a stretch, as the player's beats have them; the stretch itself where they do not.
    nonisolated static func wholeBars(_ span: Range<Double>, beats: BarBeats) -> Range<Double> {
        guard let first = beats.at(span.lowerBound)?.bar, let last = beats.at(max(span.lowerBound, span.upperBound - 1))?.bar,
              first <= last, let whole = beats.span(bars: first...last) else { return span }
        return whole
    }

    /// A finding's bars sound no more: they ended or were stopped (`stopped`), or another loop took their place. The
    /// engine loops what the playback model says again, which brings the piece's own sound back (`Player.applyLoop`).
    private func endHearing(stopped: Bool) {
        guard hearing != nil, stopped ? player.state == .stopped : !player.hearingAlone else { return }
        hearing = nil
        player.perform([PlaybackModel.engineLoop(player.model).map { TransportStep.loop($0) } ?? .loopOff])
    }
}
