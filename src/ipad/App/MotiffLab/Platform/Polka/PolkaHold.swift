import SwiftUI

/// A − or + held steps faster the longer it is held (kit rules, «Скорость (и у нот, и у записи)»: «удержание шагает
/// быстрее»): its schedule and the button style that runs it. Only the speed's − and + use it (PolkaTempo `accelerates`);
/// the other steppers keep the system's repeat. Its times are the kit's tokens (`behavior.repeat-…`).
enum PolkaHold {
    /// When the next step of a hold comes, in seconds from the press, after the step at `last` (nil before the first):
    /// the first after `repeatDelay`, then every `repeatInterval`, and once the hold has lasted `repeatFastAfter`, every
    /// `repeatIntervalFast`.
    static func next(after last: TimeInterval?) -> TimeInterval {
        guard let last else { return PolkaBehavior.repeatDelay }
        return last + (last < PolkaBehavior.repeatFastAfter ? PolkaBehavior.repeatInterval : PolkaBehavior.repeatIntervalFast)
    }

    /// One press of a held − or +, tap or hold (E-speed-2): a hold's step comes only while the press lasts, and the lift
    /// of a hold that has stepped is no step more. A slide off ends the press without the button's action.
    struct Press {
        private(set) var holding = false
        /// Whether this press has stepped by the schedule, so the tap its lift makes is not one step more.
        private var stepped = false

        /// The finger is down: a new press, nothing stepped yet (a slide off before it may have left `stepped`).
        mutating func begin() {
            holding = true
            stepped = false
        }

        /// A step of the schedule is due: whether it steps, only while the press lasts.
        mutating func due() -> Bool {
            guard holding else { return false }
            stepped = true
            return true
        }

        /// The press ends, by a lift or a slide off: the schedule steps no more.
        mutating func end() {
            holding = false
        }

        /// The button's action, which only a lift on it makes: whether it steps, a tap's one step, none after a hold.
        mutating func lifted() -> Bool {
            defer { stepped = false }
            return !stepped
        }
    }
}

/// The press style of a − or + that steps on while held: the look is `PolkaPressStyle`'s; a press calls `held(true)` and
/// its end, a lift or a slide off the button, `held(false)` (`PolkaHeldStep` runs the steps).
struct PolkaHoldStyle: ButtonStyle {
    let look: PolkaPressStyle
    let held: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        look.makeBody(configuration: configuration)
            .onChange(of: configuration.isPressed) { _, pressed in held(pressed) }
    }
}

/// A − or + that steps once when tapped and, held, steps by `PolkaHold`'s schedule until it is let go or turned off.
/// A hold that has stepped takes no step more as it is let go (E-speed-2). Starts a task while held.
struct PolkaHeldStep<Label: View>: View {
    let look: PolkaPressStyle
    let step: () -> Void
    @ViewBuilder let label: () -> Label
    @State private var holding: Task<Void, Never>?
    @State private var press = PolkaHold.Press()

    var body: some View {
        Button {
            if press.lifted() { step() }
        } label: {
            label()
        }
        .buttonStyle(PolkaHoldStyle(look: look) { pressed in pressed ? startHolding() : stopHolding() })
        .onDisappear(perform: stopHolding)
    }

    private func startHolding() {
        stopHolding()
        press.begin()
        holding = Task { @MainActor in
            var last: TimeInterval?
            while !Task.isCancelled {
                let next = PolkaHold.next(after: last)
                try? await Task.sleep(for: .seconds(next - (last ?? 0)))
                guard !Task.isCancelled, press.due() else { return }
                step()
                last = next
            }
        }
    }

    private func stopHolding() {
        press.end()
        holding?.cancel()
        holding = nil
    }
}
