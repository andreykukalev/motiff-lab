import Foundation

/// What «Звук записи» and the shelf's speed offer of a recording's sound (2.0 stage 2; brief 4.13.10; canvas ZV-17),
/// within the limits music-core answers (`RecordingWorkAnswer.Limits`, decision record 0042): no limit is written here.
extension RecordingWorkAnswer.Limits {
    var speeds: ClosedRange<Int> { minSpeedPercent...max(minSpeedPercent, maxSpeedPercent) }
    var semitones: ClosedRange<Int> { -max(0, maxSemitones)...max(0, maxSemitones) }
    var cents: ClosedRange<Int> { -max(0, maxCents)...max(0, maxCents) }
}

/// One change of a recording's sound, as the panel and the shelf ask for it: the setting and its new value.
enum RecordingSoundChange: Equatable, Sendable {
    case speed(Int)
    case semitones(Int)
    case cents(Int)
}

extension RecordingWorkAnswer.Sound {
    /// A shift of the pitch as it is written, with its sign: «+3», «−20» (the minus sign, not a hyphen), «0».
    static func signed(_ value: Int) -> String {
        value > 0 ? "+\(value)" : value < 0 ? "\u{2212}\(-value)" : "0"
    }
}
