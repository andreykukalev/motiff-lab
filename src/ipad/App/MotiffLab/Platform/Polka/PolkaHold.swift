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
    /// Whether the hold under way has stepped, so the tap its lift makes is not one step more.
    @State private var stepped = false

    var body: some View {
        Button {
            if stepped { stepped = false } else { step() }
        } label: {
            label()
        }
        .buttonStyle(PolkaHoldStyle(look: look) { pressed in pressed ? startHolding() : stopHolding() })
        .onDisappear(perform: stopHolding)
    }

    private func startHolding() {
        stopHolding()
        stepped = false
        holding = Task { @MainActor in
            var last: TimeInterval?
            while !Task.isCancelled {
                let next = PolkaHold.next(after: last)
                try? await Task.sleep(for: .seconds(next - (last ?? 0)))
                guard !Task.isCancelled else { return }
                stepped = true
                step()
                last = next
            }
        }
    }

    private func stopHolding() {
        holding?.cancel()
        holding = nil
    }
}
