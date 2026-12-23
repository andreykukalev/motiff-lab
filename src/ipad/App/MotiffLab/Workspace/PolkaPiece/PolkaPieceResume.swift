import Foundation

/// The resume point of a visit to a piece (#327): where the musician stopped, as music-core keeps it in the project
/// (`resume`, `resume.save`). Read as the piece opens and kept as the screen goes or the app leaves it; the one owner
/// of which point this visit keeps. What the screen does with the place read is PolkaPieceAsLeft's.
/// Music-core runs off the main thread (`MusicCore.run`).
@MainActor
final class PolkaPieceResume {
    /// The resume point this visit keeps (music-core's id), once read or saved.
    private var point: String?
    private let piece: Int32
    private let score: ScoreController
    private let player: Player

    init(piece: Int32, score: ScoreController, player: Player) {
        self.piece = piece
        self.score = score
        self.player = player
    }

    /// The project's latest resume point; nil where it has none.
    func read() async -> ResumePlace? {
        let id = piece
        let answer = await MusicCore.run { PieceCore(piece: id).send(.resume) }
        guard let place = ResumePlace(answer: answer) else { return nil }
        point = place.id
        return place
    }

    /// Where the musician is now, read before the player stops, with the `cursor` (the player's unless given); while bars
    /// sound alone (`Player.alone`), where the piece stood before them. No hand where the notes have none apart, or the
    /// sound did not load to tell it: the point keeps its own.
    func now(cursor: Double? = nil) -> ResumePlace.Now {
        let stood = player.alone?.before
        return ResumePlace.Now(
            passage: score.selectionModel.selection.map { $0.onset..<$0.end },
            tick: stood?.tick ?? cursor ?? player.tick,
            focused: score.focusModel.focused,
            tempoPercent: player.tempoPercent,
            hands: player.handsHeld.canSeparate ? player.sound.hands : nil,
            loop: stood.map { PlaybackModel.engineLoop($0) != nil } ?? (player.loop != nil)
        )
    }

    /// Keeps where the musician is as the project's resume point (`resume.save`), before the project file is written.
    func keep(_ now: ResumePlace.Now) async {
        let id = piece
        let request = ResumePlace.saveRequest(
            id: point, passage: now.passage, at: now.tick, focused: now.focused, tempoPercent: now.tempoPercent, hands: now.hands, loop: now.loop, now: Date()
        )
        let answer = await MusicCore.run { PieceCore(piece: id).send(.resumeSave, request) }
        if let saved = facadeObject(answer)?["saved"] as? [String: Any], let kept = ResumePlace(point: saved) {
            point = kept.id
        }
    }
}
