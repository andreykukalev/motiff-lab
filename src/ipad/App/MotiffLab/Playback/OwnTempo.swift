import Foundation

/// A tempo of one's own typed for the playing (brief 4.4.5, the owner's answer 2 of 7.22): a whole number of the
/// meter's beats a minute. The pace takes it as the nearest whole percent of the piece's tempo while that is within the pace's
/// range, and does not take a slower or a faster one, which says the bound it passed.
enum OwnTempo: Equatable, Sendable {
    /// Nothing typed that reads as a whole number above zero.
    case none
    /// The pace in percent the typed tempo is.
    case pace(Int)
    /// Slower than the pace goes: the fewest beats a minute it plays.
    case tooSlow(least: Int)
    /// Faster than the pace goes: the most beats a minute it plays.
    case tooFast(most: Int)
}

extension TempoReading {
    /// The fewest and the most whole beats a minute the pace's range is heard at, as «Скорость» says them (72 a minute: 18
    /// to 108).
    var heardRange: ClosedRange<Int> {
        let least = max(heard(at: Self.percentRange.lowerBound), 1)
        return least...max(least, heard(at: Self.percentRange.upperBound))
    }

    /// What `typed` comes to as a tempo of one's own in beats a minute.
    func ownTempo(_ typed: String) -> OwnTempo {
        guard let beats = TypedTempo.beats(typed) else { return .none }
        let range = heardRange
        if beats < range.lowerBound { return .tooSlow(least: range.lowerBound) }
        if beats > range.upperBound { return .tooFast(most: range.upperBound) }
        return .pace(Self.clamped(Int((Double(beats) * 100 / beatsPerMinute).rounded())))
    }
}
