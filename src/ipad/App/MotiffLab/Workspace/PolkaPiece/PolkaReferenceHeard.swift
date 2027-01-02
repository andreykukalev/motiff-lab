import Foundation

/// A chord or a scale of the reference heard once at a place of the piece, in its own piano and tempo.
@MainActor
struct PolkaReferenceHeard {
    let session: PolkaPieceSession

    /// The Play of `id`: what `reference.sound` answers to `fields`, from `tick` on; the chosen place and the cursor stay. Pressed again while it
    /// sounds, it stops. Starts or stops the sound.
    func press(_ id: String, _ fields: [String: Any], at tick: Double) {
        let request = facadeRequest(fields), end = session.player.barBeats.bars.last?.end ?? 0
        session.tools.answersSound.press(id) {
            guard let score = await MusicCore.run({ PlaybackScore.read(PieceCore.sendWithoutPiece(.referenceSound, request)) }) else { return [] }
            return [Self.pass(score.notes, at: tick, within: end)]
        }
    }

    /// `notes` from tick 0 on moved to `tick`, or earlier where the piece ends before them.
    nonisolated static func pass(_ notes: [PlaybackNote], at tick: Double, within end: Double) -> PolkaHeardAlone<String>.Pass {
        let length = notes.map { $0.onset + $0.duration }.max() ?? 0
        let from = max(0, min(tick, end - length))
        return PolkaHeardAlone<String>.Pass(from..<from + length, of: notes.map { note in
            var moved = note
            moved.onset += from
            return moved
        })
    }
}
