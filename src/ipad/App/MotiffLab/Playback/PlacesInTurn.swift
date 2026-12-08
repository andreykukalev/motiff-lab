import Foundation

/// «Слушать подряд» (v1.17 plan item 1): places of the piece heard one after another in the piece's order, each once,
/// with a short pause between them, through the one player (`Player.setLoop(_:from:play:once:)`), the score following as
/// it follows any playback. It holds only which place sounds; the transport and the loop stay the player's.
/// Anything else the player is asked meanwhile ends it (E-harmony-9): another loop (a selection, the map, Expand), a pause,
/// or the workspace's `stopInTurn` on a touch of the notes, which pauses the sound too. Owned by the score's workspace,
/// asked through Insights' callbacks.
@MainActor
final class PlacesInTurn {
    /// What a change of the transport or the loop means for the place that sounds.
    enum Step: Equatable {
        /// Still sounding, or not started yet.
        case wait
        /// Heard through: the next one, after the pause.
        case next
        /// The player was asked something else: the run ends.
        case end
    }

    /// The silence between two places: a breath, as a player would leave before playing the next.
    static let pause: Duration = .milliseconds(800)

    /// The place sounding, or about to after the pause, by its index; nil while none. Told by `changed`.
    private(set) var current: Int?
    /// Which place sounds changed (nil: the run ended, by its end or the player's); Insights rings it.
    var changed: ((Int?) -> Void)?
    /// The run ended while the player still looped its place (its end, Stop, a pause): the workspace gives the player back
    /// the loop the selection wants. Not called when another owner took the loop (E-harmony-9).
    var ended: (() -> Void)?

    private var places: [Range<Double>] = []
    /// The place has been heard playing since it was started: a stop before that is the engine still starting it.
    private var started = false
    private var waiting: Task<Void, Never>?
    private weak var player: Player?

    /// What a change means while `place` sounds: the loop on it no more ends the run; playing waits; stopped once it played
    /// and back at its start (a passage played once stops there) is heard through, stopped elsewhere is the player's pause.
    nonisolated static func step(
        place: Range<Double>, started: Bool, state: TransportState, loop: Range<Double>?, tick: Double
    ) -> Step {
        guard loop == place else { return .end }
        if state == .playing || !started { return .wait }
        return abs(tick - place.lowerBound) < 1 ? .next : .end
    }

    /// Plays `places` in turn from the first on `player`, ending a run under way first. Changes the player's loop and
    /// transport; says which place sounds through `changed`.
    func start(_ places: [Range<Double>], on player: Player) {
        stop()
        guard !places.isEmpty else { return }
        self.places = places
        self.player = player
        play(0)
    }

    /// Ends a run under way where it is (nothing when none); while the player still loops its place, the workspace gives it
    /// back the selection's loop (`ended`).
    func stop() {
        guard let current else { return }
        let holdsLoop = player?.loop == places[current]
        waiting?.cancel()
        waiting = nil
        self.current = nil
        places = []
        changed?(nil)
        if holdsLoop { ended?() }
    }

    /// The transport or the loop changed (the workspace's reactions on `player.state` and `player.loop`): the run waits, goes
    /// on to the next place after the pause, or ends.
    func followed(state: TransportState, loop: Range<Double>?, tick: Double) {
        guard let current else { return }
        if waiting != nil {
            // In the pause: another loop, or Play pressed, is the player's.
            if loop != places[current] || state == .playing { stop() }
            return
        }
        if state == .playing { started = true }
        switch Self.step(place: places[current], started: started, state: state, loop: loop, tick: tick) {
        case .wait:
            return
        case .end:
            stop()
        case .next:
            guard current + 1 < places.count else {
                stop()
                return
            }
            waiting = Task { [weak self] in
                try? await Task.sleep(for: Self.pause)
                guard let self, !Task.isCancelled else { return }
                self.waiting = nil
                self.play(current + 1)
            }
        }
    }

    private func play(_ index: Int) {
        guard let player else {
            stop()
            return
        }
        current = index
        started = false
        changed?(index)
        player.setLoop(places[index], from: places[index].lowerBound, once: true)
    }
}
