import Foundation

/// The tempo played as a share of the piece's own (kit of 29.12, «Темп»): 0.7 of ♪ = 144 is ♪ = 101. Exact, so that any
/// whole number of beats a minute can be set (97 of 144 is 0.6736…). Its limits and its words, in one place.
enum TempoShare {
    static let range = PolkaBehavior.tempoMin...PolkaBehavior.tempoMax
    /// The piece's own tempo.
    static let whole = 1.0

    static func clamped(_ share: Double) -> Double {
        min(range.upperBound, max(range.lowerBound, share))
    }

    /// The share as the piece's file holds it, the nearest whole percent it can (`ResumePlace.tempoRange`); the exact share is
    /// kept beside it on this iPad (`KeptTempo`).
    static func filePercent(_ share: Double) -> Int {
        let range = ResumePlace.tempoRange
        return min(range.upperBound, max(range.lowerBound, Int((share * 100).rounded())))
    }

    /// The share a whole number of `percent` is.
    static func share(_ percent: Int) -> Double { Double(percent) / 100 }

    /// To hundredths, as it is written.
    static func rounded(_ share: Double) -> Double { (share * 100).rounded() / 100 }

    /// As it is written, «0.7», «0.72», «1.0»: to hundredths, with no zero that says nothing and a dot in every language.
    static func text(_ share: Double) -> String {
        let hundredths = Int((share * 100).rounded())
        let (whole, rest) = hundredths.quotientAndRemainder(dividingBy: 100)
        return rest % 10 == 0 ? "\(whole).\(rest / 10)" : "\(whole)." + (rest < 10 ? "0" : "") + String(rest)
    }

    /// The next share of the grid of `step` up or down, within the range: how a tempo whose beats are not known steps.
    static func stepped(_ share: Double, by step: Double, up: Bool) -> Double {
        let at = (share / step * thousandths).rounded() / thousandths
        let next = up ? at.rounded(.down) + 1 : at.rounded(.up) - 1
        return clamped((next * step * thousandths).rounded() / thousandths)
    }

    private static let thousandths = 1000.0
}

/// The marks of an ordinary metronome, by which − and + on the shelf go (kit of 29.12, `behavior.speed-step`): 40 to 60 by 2,
/// 60 to 72 by 3, 72 to 120 by 4, 120 to 144 by 6, 144 to 208 by 8; under 40 by 2 and over 208 by 8.
enum MetronomeMarks {
    private static let bands: [(from: Int, to: Int, step: Int)] = [(0, 60, 2), (60, 72, 3), (72, 120, 4), (120, 144, 6), (144, .max, 8)]

    /// The first mark above or below `beats`, itself a mark or between two (101 goes up to 104, down to 100).
    static func next(from beats: Int, up: Bool) -> Int {
        guard let band = bands.first(where: { up ? $0.from <= beats && beats < $0.to : $0.from < beats && beats <= $0.to }) else { return beats }
        let passed = (up ? beats - band.from : beats - band.from - 1) / band.step
        return band.from + (up ? passed + 1 : passed) * band.step
    }
}
