import Foundation

/// A tempo tapped with a finger («Настучать темп», canvas PD-12): the mean of the last taps, from the third on. A pause
/// longer than the slowest beat, or a tap well off the beat so far, begins another tempo.
struct TempoTaps: Equatable {
    private static let least = 3
    /// The taps it is the mean of, so a tempo that drifts is followed.
    private static let most = 6
    /// How far from the mean beat a tap may be and still count on, as a share of it, longer or shorter.
    private static let uneven = 1.5
    /// A little longer than the slowest beat the metronome has.
    private static let pause = 60 / Double(MetronomeTempo.range.lowerBound) * 1.2

    private var times: [TimeInterval] = []

    /// A tap at `now`, in seconds; the tempo in beats a minute the taps give, within the metronome's, or nil so far.
    mutating func tap(at now: TimeInterval) -> Int? {
        if let last = times.last {
            let gap = now - last
            if gap > Self.pause {
                times = []
            } else if let beat, gap > beat * Self.uneven || gap < beat / Self.uneven {
                times = [last]
            }
        }
        times = (times + [now]).suffix(Self.most)
        guard times.count >= Self.least, let beat, beat > 0 else { return nil }
        return MetronomeTempo.clamped(Int((60 / beat).rounded()))
    }

    /// The mean time between the taps; nil before the second.
    private var beat: TimeInterval? {
        guard let first = times.first, let last = times.last, times.count > 1 else { return nil }
        return (last - first) / Double(times.count - 1)
    }
}
