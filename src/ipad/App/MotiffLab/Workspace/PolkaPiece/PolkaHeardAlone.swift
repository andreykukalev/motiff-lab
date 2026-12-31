import Combine
import Foundation

/// Bars of the piece heard once in place of its own sound (`Player.hearAlone`), at a press of a Play beside words about
/// them: a rhythm's finding, an assistant's action. The one owner of which of them sounds (`sounding`, by the button's
/// `ID`) and of its passes, one after another («Сыграть оба варианта»); the chosen place, its repeat and the cursor are
/// as they were once they end (E-large-5; brief 6.8.8: «Послушать» changes no place).
@MainActor
final class PolkaHeardAlone<ID: Equatable>: ObservableObject {
    /// What sounds now; nil while nothing does.
    @Published private(set) var sounding: ID?
    /// Which of its passes that is.
    @Published private(set) var pass = 0

    /// Bars and the notes heard over them.
    struct Pass {
        let bars: Range<Double>
        let notes: [PlaybackNote]

        /// `notes` of the piece as far as they begin in `bars`.
        init(_ bars: Range<Double>, of notes: [PlaybackNote]) {
            self.bars = bars
            self.notes = notes.filter { bars.contains($0.onset) }
        }
    }

    private let player: Player
    /// What music-core is being asked the notes of; nil while nothing is.
    private var asking: ID?
    /// The bars of the pass that sounds, and the passes still to sound after it.
    private var bars: Range<Double> = 0..<0
    private var later: [Pass] = []
    /// How the piece stood before the first pass; nil once the musician moved the cursor or the place meanwhile.
    private var before: PlaybackModel.State?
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
        player.$alone.removeDuplicates()
            .sink { [weak self] alone in
                guard let self, !starting else { return }
                if let alone {
                    if alone.before == nil {
                        before = nil
                        later = []
                    }
                    return
                }
                let pass = started
                // Looked at once the player has its new state; it stays till then, or the repeat and the cursor would not come back.
                Task { self.ended(pass) }
            }
            .store(in: &following)
    }

    /// The Play of `id`: what `passes` answers of the `bars` sounds, each pass once; pressed again while it sounds, it
    /// stops. A second press while the notes are being read starts nothing again. Starts or stops the sound.
    func press(_ id: ID, over bars: Range<Double>, passes: @escaping @MainActor () async -> [[PlaybackNote]]) {
        press(id) { await passes().map { Pass(bars, of: $0) } }
    }

    /// The same with bars of its own for each pass («Послушать все места подряд»).
    func press(_ id: ID, passes: @escaping @MainActor () async -> [Pass]) {
        if sounding == id { return stop() }
        guard asking != id else { return }
        asking = id
        Task {
            let read = await passes()
            // Another was pressed, or what it belongs to went (`forget`), while the notes were read.
            guard asking == id else { return }
            asking = nil
            guard let first = read.first, !read.contains(where: \.notes.isEmpty) else { return }
            (sounding, pass) = (id, 0)
            // Another Play's sound takes over where it stands: the piece stood as it did before that one.
            before = player.alone?.before ?? player.model
            later = Array(read.dropFirst())
            sound(first)
        }
    }

    /// What sounds or was pressed here stops. Stops the sound.
    func stop() {
        asking = nil
        later = []
        if sounding != nil { player.stopAlone() }
    }

    /// What was pressed is no longer there: notes still being read will not sound.
    func forget() {
        asking = nil
    }

    private func sound(_ pass: Pass) {
        bars = pass.bars
        started += 1
        starting = true
        player.hearAlone(pass.notes, over: bars, before: before)
        starting = false
    }

    /// The pass sounds no more. Heard through (played once, the player stands at its start again), the next one follows;
    /// else the piece's own sound comes back, the engine looping what the playback model says again (`Player.applyLoop`),
    /// and the cursor goes back to where it stood; unless another owner took the player by now.
    private func ended(_ pass: Int) {
        guard sounding != nil, pass == started else { return }
        if let next = later.first, !player.hearingAlone, player.state == .stopped, abs(player.tick - bars.lowerBound) < 1 {
            later.removeFirst()
            self.pass += 1
            sound(next)
            return
        }
        later = []
        sounding = nil
        guard !player.hearingAlone, player.loop == nil else { return }
        player.perform([PlaybackModel.loopStep(player.model)])
        guard let before else { return }
        if before.leadIn || player.model.once { player.apply(.place(before.tick)) } else { player.seek(to: before.tick) }
    }
}
