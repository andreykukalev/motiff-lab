import Foundation

/// «Постепенно ускорять» (v1.13 plan item 3, the v2.0 concept's item 3, the lead's decision 3): the loop's gradual tempo
/// ramp, its numbers as the player chose them, kept on this iPad and never in a project file, and the rule of its steps.
/// It counts times round the loop, not time. The pace it sets is `TempoSetting.percent`, the one pace, and the ramp under
/// way is `TempoSetting.ramp`; nothing here keeps a copy of either. The wraps are the engine's (`PositionReport.laps`).
struct TempoRamp: Equatable, Codable, Sendable {
    /// The pace it starts at, the pace it goes up to and holds, the step, and how many times round between two steps.
    var from = 70
    var to = 100
    var step = 5
    var every = 2

    /// The choices Цикл's menu offers; all within the pace's 25 % to 150 % (`TempoReading.percentRange`).
    static let fromChoices = [50, 60, 70, 80, 90]
    static let toChoices = [80, 90, 100, 110, 120]
    static let stepChoices = [1, 2, 5, 10]
    static let everyChoices = [1, 2, 3, 4]

    /// Where the numbers are kept on this iPad.
    static let key = "motiff.tempoRamp"

    /// The pace after `laps` times round: `step` more every `every` times, from `from`, held at `to` once reached.
    func pace(after laps: Int) -> Int {
        let steps = max(0, laps) / max(1, every)
        return TempoReading.clamped(min(target, from + steps * step))
    }

    /// The pace it holds at: `to`, or `from` where `to` is not above it (E-ramp-7).
    var target: Int { max(from, to) }

    /// The targets offered with this start: only those above it.
    var toOffered: [Int] { Self.toChoices.filter { $0 > from } }

    /// The ramp starting at `value`; a target not above it goes to the first one that is (E-ramp-7).
    func starting(at value: Int) -> TempoRamp {
        var next = self
        next.from = value
        if next.to <= value { next.to = next.toOffered.first ?? value }
        return next
    }

    /// The numbers kept on this iPad, or the defaults (70 % to 100 %, +5 % every 2 times round) where none are kept or
    /// one is not among the choices.
    static func kept(in defaults: UserDefaults = .standard) -> TempoRamp {
        guard let data = defaults.data(forKey: key), let kept = try? JSONDecoder().decode(TempoRamp.self, from: data),
              fromChoices.contains(kept.from), toChoices.contains(kept.to), stepChoices.contains(kept.step),
              everyChoices.contains(kept.every) else { return TempoRamp() }
        return kept
    }

    /// Keeps the numbers on this iPad.
    func keep(in defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }

    /// A ramp under way over the passage it was started on, as it sounds now (`TempoSetting.carryRamp`): its numbers and
    /// the times round counted since.
    struct Run: Equatable {
        var ramp: TempoRamp
        var passage: Range<Double>
        var laps = 0

        /// The pace the ramp has come to.
        var pace: Int { ramp.pace(after: laps) }
        /// The time round after which it goes faster («быстрее после 4-го»); nil once it holds its target.
        var nextStep: Int? {
            pace < ramp.target ? (laps / max(1, ramp.every) + 1) * max(1, ramp.every) : nil
        }
    }

    /// A step the ramp took (`TempoSetting.stepped`): the pace it came to, and whether that is the pace it holds at.
    struct Step: Equatable, Sendable {
        var pace: Int
        var reached: Bool
    }
}

extension Player {
    /// «Постепенно ускорять» turned on from Цикл's menu over the selection: Цикл on if it was off (the ramp counts times round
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
