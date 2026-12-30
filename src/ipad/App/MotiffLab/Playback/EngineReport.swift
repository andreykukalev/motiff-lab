import Foundation

// What the playback engine (PlaybackEngine.swift) reports to the main thread, about 30 times a second while it plays; its
// messages and its rendering stay in the engine's file. Moved out of it when the loop's wraps were counted (v1.13
// tempo-ramp), as that file is over its size.

struct PositionReport: Sendable, Equatable {
    /// By when a player has told where it stands after a step of it: three polls of the reports (`Player.startPolling`).
    static let toldWithin = Duration.milliseconds(100)

    /// Canonical tick at the start of `frame`.
    var tick: Double
    var state: TransportState
    /// The frame the tick belongs to, counted from the engine's first block; -1 when reported between blocks.
    var frame: Int
    /// Ticks per second at the current tempo and rate; 0 when not playing, and while a count goes before the music.
    var ticksPerSecond: Double
    var loopStart: Double
    var loopEnd: Double
    /// The pass of an alternating loop that is playing, from 0; -1 when the engine is not alternating.
    var pass: Int
    /// The times the playing went round a loop back to its start since the engine began (each pass of an alternating loop
    /// too; a loop played once never): a count, so a report missed between two polls loses no wrap. The loop's tempo ramp
    /// reads it (`TempoSetting.stepRamp`, v1.13).
    var laps = 0
    /// The loop plays once and stops at its end, never round.
    var once = false
    /// The count going before the music, nil when there is none: the position waits meanwhile.
    var countIn: CountInReport?

    /// The longest the playhead runs on from the engine's last report (v1.4 r-1b): reports come about 30 times a second, so an
    /// older one means the audio stopped (the app in the background, the screen locked, an interruption, a route
    /// change), and the playhead waits there for the next report rather than running on past the loop or the end.
    static let heardAhead = 0.25

    /// The tick heard `seconds` after this was rendered: its tick, moved on at its speed while it plays, at most
    /// `heardAhead`, and inside the loop it plays in: wrapped, or `once` no farther than its end.
    func heard(after seconds: Double) -> Double {
        guard state == .playing && ticksPerSecond > 0 else { return tick }
        let now = tick + min(max(0, seconds), Self.heardAhead) * ticksPerSecond
        guard loopEnd > loopStart && tick >= loopStart && tick < loopEnd else { return now }
        return once ? min(now, loopEnd) : loopStart + (now - loopStart).truncatingRemainder(dividingBy: loopEnd - loopStart)
    }
}

/// Where a count was at a report's frame (the engine's, or a take's clock's).
struct CountInReport: Sendable, Equatable {
    let count: CountIn
    /// Ticks to the start of the music.
    let left: Double
    let ticksPerSecond: Double

    /// Seconds to the start of the music.
    var seconds: Double { left / ticksPerSecond }

    /// The beat heard `seconds` after the report's frame (before it when negative: the sound is on its way to the
    /// speaker), as an index into the count's beats; nil before the first.
    func heard(after seconds: Double) -> Int? {
        count.sounding(left: left - seconds * ticksPerSecond)
    }
}

/// A beat of the meter reached while the metronome clicks with the notes, for the dots at the top (`MetronomeDots`).
struct ClickBeat: Sendable, Equatable {
    /// Its place in its bar, from 0, and the bar's beats.
    let index: Int
    let of: Int
    /// Whether its bar clicks: not in a bar of silence, nor once «Только отсчёт» has faded.
    let sounds: Bool
}

enum EngineReport: Sendable, Equatable {
    case position(PositionReport)
    case beat(ClickBeat, frame: Int)
    case ended(tick: Double)

    /// The frame it belongs to, counted from the engine's first block; nil where it has none.
    var frame: Int? {
        switch self {
        case .position(let position): position.frame >= 0 ? position.frame : nil
        case .beat(_, let frame): frame
        case .ended: nil
        }
    }
}
