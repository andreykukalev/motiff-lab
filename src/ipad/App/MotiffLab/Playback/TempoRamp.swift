import Foundation

/// «Ускорять по кругу» (kit of 29.12, «Темп»; canvas IN-23): the loop's gradual tempo ramp, its numbers as the player chose
/// them, kept on this iPad and never in a project file, and the rule of its steps. It counts times round the loop, not time.
/// The pace it sets is `TempoSetting.share`, the one pace, and the ramp under way is `TempoSetting.ramp`; nothing here
/// keeps a copy of either. The wraps are the engine's (`PositionReport.laps`).
struct TempoRamp: Equatable, Codable, Sendable {
    /// The pace it starts at, the pace it goes up to and holds and the step, shares of the piece's tempo (`TempoShare`), and
    /// how many times round between two steps.
    var from = 0.7
    var to = 1.0
    var step = 0.05
    var every = 2

    /// What «На 0.05×» and «каждые 2 круга» can be.
    static let stepChoices = [0.01, 0.02, 0.05, 0.1]
    static let everyChoices = [1, 2, 3, 4]

    /// Where the numbers are kept on this iPad.
    static let key = "motiff.tempoRamp.shares"

    /// How many times it gets faster from its start to its target, the last time by what is left; none where the target is not
    /// above the start (E-ramp-7).
    var steps: Int { max(0, Int(((to - from) / step - 1 / Self.precision).rounded(.up))) }

    /// How many times round in all, the ones at the target counted once more: «из 14».
    var laps: Int { (steps + 1) * max(1, every) }

    /// How many steps `laps` times round have made, no more than there are.
    func stepped(after laps: Int) -> Int { min(steps, max(0, laps) / max(1, every)) }

    /// The pace once `count` steps are made; the start itself before the first and the target itself at the last.
    func pace(at count: Int) -> Double {
        if count >= steps { return target }
        if count <= 0 { return from }
        return TempoShare.clamped(((from + Double(count) * step) * Self.precision).rounded() / Self.precision)
    }

    /// `laps` without those that only held the target, which make no step when it is pulled on (E-ramp-6).
    func climbed(_ laps: Int) -> Int { min(laps, steps * max(1, every)) }

    /// The pace after `laps` times round: `step` more every `every` times, from `from`, held at `to` once reached.
    func pace(after laps: Int) -> Double { pace(at: stepped(after: laps)) }

    /// The pace it holds at: `to`, or `from` where `to` is not above it (E-ramp-7).
    var target: Double { max(from, to) }

    /// The ramp starting or ending at another share, its two ends in their order.
    func starting(at share: Double) -> TempoRamp {
        var next = self
        next.from = min(TempoShare.clamped(share), to)
        return next
    }

    func ending(at share: Double) -> TempoRamp {
        var next = self
        next.to = max(TempoShare.clamped(share), from)
        return next
    }

    /// The numbers kept on this iPad, or the defaults (0.7 to 1.0 by 0.05 every 2 times round) where none are kept or one is
    /// not what the ramp can have.
    static func kept(in defaults: UserDefaults = .standard) -> TempoRamp {
        guard let data = defaults.data(forKey: key), let kept = try? JSONDecoder().decode(TempoRamp.self, from: data),
              TempoShare.range.contains(kept.from), TempoShare.range.contains(kept.to), kept.from <= kept.to,
              stepChoices.contains(kept.step), everyChoices.contains(kept.every) else { return TempoRamp() }
        return kept
    }

    /// Keeps the numbers on this iPad.
    func keep(in defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }

    /// A sum of shares is taken to its millionths, so that a hair over a step makes no step more.
    private static let precision = 1e6

    /// A ramp under way over the passage it was started on, as it sounds now (`TempoSetting.carryRamp`): its numbers and
    /// the times round counted since.
    struct Run: Equatable {
        var ramp: TempoRamp
        var passage: Range<Double>
        var laps = 0

        /// The pace the ramp has come to.
        var pace: Double { ramp.pace(after: laps) }
        /// The pace its next step comes to («дальше ♪ = 115»); nil once it holds its target.
        var next: Double? {
            let made = ramp.stepped(after: laps)
            return made < ramp.steps ? ramp.pace(at: made + 1) : nil
        }
    }

    /// A step the ramp took (`TempoSetting.stepped`): the pace it came to, and whether that is the pace it holds at.
    struct Step: Equatable, Sendable {
        var pace: Double
        var reached: Bool
    }
}

extension Player {
    /// «Ускорять по кругу» turned on over the selection: Цикл on if it was off (the ramp counts times round
    /// the loop, so it needs one; on, the position goes to the selection's start, T7), then the ramp from its start pace.
    /// Changes Цикл, the position and the pace; nothing without a selection (E-ramp-1).
    func startRamp() {
        guard let selection else { return }
        if !cycle { apply(.cycle) }
        tempo.startRamp(over: selection)
    }

    /// The same place, of which `range` sounds now («+1 перед местом» on or off): the model takes it as an edge moved, and
    /// the ramp goes on over it (E-ramp-4, E-leadbar-2). Changes the loop, the position and the ramp's passage.
    func resound(_ range: Range<Double>?) {
        if let range { tempo.carryRamp(to: range) }
        apply(.select(range, .edge))
    }
}
