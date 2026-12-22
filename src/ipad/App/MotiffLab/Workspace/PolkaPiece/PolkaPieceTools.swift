import Combine
import Foundation

/// Stage 3's tools of one open piece, each the one owner of its state: «Спрятать ноты» for the chosen place and what
/// ends it (PolkaHiddenNotes), the musician's takes of the place (PolkaTakes), «Аккорды по кругу» (PolkaChordRound)
/// and the trace of the musician's work (PolkaWorkTrace). Made with the session (PolkaPieceSession), which holds no
/// tool's state: this makes them, wires them to the piece and to each other, and tells them what the screen does to
/// all of them.
@MainActor
final class PolkaPieceTools {
    let hiding: PolkaHiddenNotes
    let takes: PolkaTakes
    let chords: PolkaChordRound
    let trace: PolkaWorkTrace
    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player, text: UIText) {
        self.piece = piece
        self.score = score
        self.player = player
        hiding = PolkaHiddenNotes(score: score, text: text)
        takes = PolkaTakes()
        chords = PolkaChordRound(piece: piece, score: score, player: player, text: text)
        trace = PolkaWorkTrace(piece: piece, score: score, player: player, text: text)
    }

    /// The tools wired to the piece. Once, from the session's `wire`, which gives what is its own: `stopNotes` and
    /// `playPlace` for a take (the notes' sound stops while one is recorded or heard; «Сравнить со звуком нот»). The
    /// hidden notes follow the place and sight-reading; the takes follow the place and stop when the notes play; the
    /// chords' round follows what sounds and leaves the notes while they are hidden; the trace follows the sound.
    func wire(stopNotes: @escaping () -> Void, playPlace: @escaping () -> Void) {
        hiding.wire(piece: piece)
        takes.wire(piece: piece, score: score)
        takes.stopNotes = stopNotes
        takes.playPlace = playPlace
        player.$state.removeDuplicates().filter { $0 == .playing }
            .sink { [weak self] _ in self?.takes.notesPlay() }.store(in: &following)
        chords.wire()
        // Read on the next turn of the main queue, once the change it tells of is made.
        hiding.closed.objectWillChange.receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.chords.hideMarks(self.hiding.hidden)
            }
            .store(in: &following)
        trace.wire()
    }

    /// Another view covers the notes (a recording of the piece): hidden notes show again (brief 4.9.1), a take stops
    /// and the trace is put away. Ends the hiding, the take's sound or recording and the trace's showing.
    func endForCover() {
        hiding.end()
        takes.leave()
        trace.show(false)
    }
}
