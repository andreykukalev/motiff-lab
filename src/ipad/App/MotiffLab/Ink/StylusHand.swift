import Foundation

/// The hand beside the stylus (canvas ST-01; design/polka/behavior.ru.md, 4.11.9): the palm touches the sheet a moment before
/// the stylus does, so what a touch of the sheet did in the kit's `stylus-palm` before the stylus came is put back, and while
/// the stylus is on the screen and as long after it the sheet's touches do nothing. Only times and closures, no view: who acts
/// on the sheet's touches asks it (`rests`) and tells it (`did`).
@MainActor
final class StylusHand {
    /// Whether a stylus has written on this iPad since 2.0 (`used`).
    nonisolated static let usedKey = "motiff.stylus.used"
    /// An eraser chosen before it, by the old pen or by a finger, is none of its; and a finger writes only until it came.
    nonisolated static var used: Bool { UserDefaults.standard.bool(forKey: usedKey) }

    private var down = false
    private var lifted = -TimeInterval.infinity
    /// The last thing the hand did on the sheet: when, and what puts it back.
    private var last: (at: TimeInterval, back: @MainActor () -> Void)?
    private let now: () -> TimeInterval

    init(now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.now = now
    }

    /// Whether a touch of the sheet is the palm's, and does nothing.
    var rests: Bool { down || now() - lifted < PolkaStylusMeasure.palm }

    /// A touch of the sheet did something, which `back` puts back if the stylus comes soon enough. Asked `rests` first: a touch
    /// told while the hand rests does nothing.
    func did(_ back: @escaping @MainActor () -> Void) {
        last = (at: now(), back: back)
    }

    /// What the hand did last is a finger's own, and is not put back.
    func stays() {
        last = nil
    }

    /// The stylus came to the sheet or left it. Puts back what the hand did just before it came.
    func stylus(down: Bool) {
        guard down || self.down else { return }
        self.down = down
        guard down else {
            lifted = now()
            return
        }
        let before = last
        last = nil
        if let before, now() - before.at <= PolkaStylusMeasure.palm { before.back() }
    }
}
