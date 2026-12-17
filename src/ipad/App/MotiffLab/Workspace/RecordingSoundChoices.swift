import Foundation

/// What «Звук записи» offers of a recording's sound (2.0 stage 2; brief 4.13.10; canvas B-147), within the limits
/// music-core answers (`RecordingWorkAnswer.Limits`, decision record 0042): no limit is written here, only which of
/// the allowed values get a button of their own.
extension RecordingWorkAnswer.Limits {
    /// The speeds with a button under the stepper (B-147: 50, 70, 85, 100 %), those the limits allow.
    static let speedPresets = [50, 70, 85, 100]
    /// The pause between laps is chosen in whole seconds (B-147: «нет», «1 с», «2 с», «3 с»).
    static let pauseStep = 1000

    var speeds: ClosedRange<Int> { minSpeedPercent...max(minSpeedPercent, maxSpeedPercent) }
    var semitones: ClosedRange<Int> { -max(0, maxSemitones)...max(0, maxSemitones) }
    var cents: ClosedRange<Int> { -max(0, maxCents)...max(0, maxCents) }

    var speedPresets: [Int] {
        Self.speedPresets.filter(speeds.contains)
    }

    /// A pause in the whole seconds it is named by, «2 с».
    static func seconds(of pause: Int) -> Int {
        pause / pauseStep
    }

    /// The pauses to choose from, in milliseconds: none, then every whole second up to the longest allowed.
    var pauses: [Int] {
        Array(stride(from: 0, through: max(0, maxPauseMs), by: Self.pauseStep))
    }
}

/// One change of a recording's sound, as the panel and the shelf ask for it: the setting and its new value.
enum RecordingSoundChange: Equatable, Sendable {
    case speed(Int)
    case pause(Int)
    case semitones(Int)
    case cents(Int)
}

extension RecordingWorkAnswer.Sound {
    /// The pitch is the recording's own: «Сбросить» has nothing to do.
    var ownPitch: Bool { semitones == 0 && cents == 0 }

    /// A shift of the pitch as it is written, with its sign: «+3», «−20» (the minus sign, not a hyphen), «0».
    static func signed(_ value: Int) -> String {
        value > 0 ? "+\(value)" : value < 0 ? "\u{2212}\(-value)" : "0"
    }
}
