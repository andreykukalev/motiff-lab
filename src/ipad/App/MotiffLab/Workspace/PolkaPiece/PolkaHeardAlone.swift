import Combine
import Foundation

/// Bars of the piece heard once in place of its own sound (`Player.hearAlone`), at a press of a Play beside words about
/// them: a rhythm's finding, an assistant's action. The one owner of which of them sounds (`sounding`, by the button's
/// `ID`) and of its passes, one after another («Сыграть оба варианта»); the chosen place and its repeat are as they were
/// once they end (brief 6.3: «Послушать» changes no place).
@MainActor
final class PolkaHeardAlone<ID: Equatable>: ObservableObject {
    /// What sounds now; nil while nothing does.
    @Published private(set) var sounding: ID?

    private let player: Player
    /// What music-core is being asked the notes of; nil while nothing is.
    private var asking: ID?
    private var bars: Range<Double> = 0..<0
    /// The passes still to sound after this one.
    private var later: [[PlaybackNote]] = []
    /// The passes started here so far, and whether one is being started now: the player lets go of what sounded before
    /// it, which is no end of this one.
    private var started = 0
    private var starting = false
    private var following: Set<AnyCancellable> = []

    init(player: Player) {
        self.player = player
    }

    /// Follows the player for the end of the sound: it ended, was stopped, or another owner took the player's loop. Once.
    func wire() {
        player.$hearingAlone.removeDuplicates().filter { !$0 }
            .sink { [weak self] _ in
                guard let self, !starting else { return }
                let pass = started
                // Looked at once the player has its new state.
                Task { [weak self] in self?.ended(pass) }
            }
            .store(in: &following)
    }

    /// The Play of `id`: what `passes` answers of the `bars` sounds, each pass once; pressed again while it sounds, it
    /// stops. A second press while the notes are being read starts nothing again. Starts or stops the sound.
    func press(_ id: ID, over bars: Range<Double>, passes: @escaping @MainActor () async -> [[PlaybackNote]]) {
        if sounding == id {
            later = []
            player.stopAlone()
            return
        }
        guard asking != id else { return }
        asking = id
        Task {
            let read = await passes().map { $0.filter { bars.contains($0.onset) } }
            // Another was pressed, or what it belongs to went (`forget`), while the notes were read.
            guard asking == id else { return }
            asking = nil
            guard let first = read.first, !read.contains(where: \.isEmpty) else { return }
            sounding = id
            self.bars = bars
            later = Array(read.dropFirst())
            sound(first)
        }
    }

    /// What was pressed is no longer there: notes still being read will not sound.
    func forget() {
        asking = nil
    }

    private func sound(_ notes: [PlaybackNote]) {
        started += 1
        starting = true
        player.hearAlone(notes, over: bars)
        starting = false
    }

    /// The pass sounds no more. Heard through (played once, the player stands at its start again), the next one follows;
    /// else the piece's own sound comes back: the engine loops what the playback model says again (`Player.applyLoop`),
    /// unless notes of another owner sound in the piece's place by now.
    private func ended(_ pass: Int) {
        guard sounding != nil, pass == started else { return }
        if let next = later.first, !player.hearingAlone, player.state == .stopped, abs(player.tick - bars.lowerBound) < 1 {
            later.removeFirst()
            sound(next)
            return
        }
        later = []
        sounding = nil
        guard !player.hearingAlone else { return }
        player.perform([PlaybackModel.engineLoop(player.model).map { TransportStep.loop($0) } ?? .loopOff])
    }
}
