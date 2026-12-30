import Combine

/// «Повтор» while the window «Падающие ноты» is open with a place (brief 4.4.10: «место здесь повторяется всегда»): the
/// place repeats there whatever the musician's «Повтор» was, and theirs comes back as the window closes or the place goes.
/// It holds the player's repeat (`Player.cycle`) meanwhile and gives the musician's own to who keeps it or puts it back
/// (`PolkaOwnRepeat`).
@MainActor
final class PolkaPlaceRepeat: PolkaOwnRepeat {
    private var held = PolkaHeldRepeat()
    private let window: PolkaFallingWindow
    private let player: Player
    private var following: AnyCancellable?

    init(window: PolkaFallingWindow, player: Player) {
        self.window = window
        self.player = player
    }

    /// Follows the window, the place and «Повтор»: looked at once the models have their new values. Once.
    func wire() {
        following = Publishers.Merge3(window.$open.removeDuplicates().map { _ in }, window.$place.removeDuplicates().map { _ in },
                                      player.$cycle.removeDuplicates().map { _ in })
            .sink { [weak self] in Task { [weak self] in self?.hold() } }
    }

    var ownRepeat: Bool? { held.before }

    /// Changes the player's repeat, or what it is again as the window closes.
    func takeRepeat(_ on: Bool) {
        if window.repeats {
            held.before = on
        } else if player.cycle != on {
            player.apply(.cycle)
        }
    }

    /// Changes the player's repeat where the window asks another; the cursor stays where it is, in a place brought back too.
    private func hold() {
        if held.toggles(holds: window.repeats, cycle: player.cycle) { player.apply(.hold(!player.cycle)) }
    }
}

/// What «Повтор» was before the window held it on.
struct PolkaHeldRepeat: Equatable {
    /// «Повтор» as the musician had it when the place began to repeat by itself, or when the piece was left so; nil while
    /// «Повтор» is their own.
    var before: Bool?

    /// The window `holds` the repeat or not, and the player repeats or not (`cycle`): whether «Повтор» is to be toggled
    /// now. Held, a repeat that is off goes on, also when it was turned off there; let go, the musician's own comes back.
    mutating func toggles(holds: Bool, cycle: Bool) -> Bool {
        if holds {
            if before == nil { before = cycle }
            return !cycle
        }
        guard let was = before else { return false }
        before = nil
        return cycle != was
    }
}
