import Foundation

/// A place: the bar's printed number (0 for a pickup, as music-core numbers it) and the beat as a selection counts it. Its
/// words, the old interface's, are in UIText.swift (`words`, `barWords`).
struct BarBeat: Equatable, Sendable {
    var bar: Int
    var beat: Int

    /// bar.beat, "16.2": the short form the roll's heading and a phrase boundary's «Вернуть найденную» still show.
    var text: String { "\(bar).\(beat)" }
}
