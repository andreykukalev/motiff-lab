import Foundation

/// The note a metronome mark counts in: the meter's own, a dotted one in 6/8 and the other compound meters (brief 4.4.8;
/// kit, «Метроном»: «в 3/8 это восьмые»). Which one a meter counts is music-core's (`countTicks`); here it only gets its
/// sign and its words. The raw value is its length in ticks.
enum CountedNote: Double, CaseIterable, Sendable {
    case thirtySecond = 60
    case sixteenth = 120
    case eighth = 240
    case quarter = 480
    case dottedQuarter = 720
    case half = 960
    case whole = 1920

    /// As a metronome mark writes it.
    var sign: String {
        switch self {
        case .thirtySecond: "𝅘𝅥𝅰"
        case .sixteenth: "𝅘𝅥𝅯"
        case .eighth: "♪"
        case .quarter: "♩"
        case .dottedQuarter: "♩."
        case .half: "𝅗𝅥"
        case .whole: "𝅝"
        }
    }

    /// The end of its keys in the words («восьмых»).
    var name: String { String(describing: self) }

    /// A minute's beats of this note for `quarters` quarter notes a minute.
    func perMinute(quarters: Double) -> Double { quarters * Self.quarter.rawValue / rawValue }
}
