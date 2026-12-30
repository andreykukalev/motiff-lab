import Foundation

/// The metronome's click pattern as the musician set it (brief 4.4.8 as added on 14 December 2026, 7.9; canvas B-44):
/// what of the bar clicks, and bars of clicks followed by bars of silence. Only the choice lives here: where a pattern
/// clicks is music-core's rule (`Playback/ClickPattern`, asked by `metronome.clicks` and `playback.clicks`), and both
/// clicks, the metronome's own (`ClickBar`) and the engine's with the notes (`ClickTrack`), only sound what it answers.
struct ClickPattern: Equatable, Sendable {
    /// What of the bar clicks; the raw value is music-core's name for it.
    enum What: String, CaseIterable, Sendable {
        case beat, halves, thirds, quarters, first, between
    }

    /// The bars of clicks, and of silence, a pattern takes (music-core's `ClickPattern.MostBars`).
    static let bars = 1...16
    /// The beats of the bar a picture of a pattern shows (canvas B-44 draws three), or the bar's own when fewer.
    static let pictureBeats = 3

    var what = What.beat
    /// «Такты тишины»: bars of clicks followed by bars of silence. Off, the counts stay as chosen.
    var silence = false
    var clickBars = 2
    var silentBars = 2

    /// The pattern as a request names it, for a bar of `beats` beats (`metronome.clicks`) or for a piece's bars.
    func fields(beats: Int? = nil) -> [String: Any] {
        var fields: [String: Any] = ["what": what.rawValue]
        if silence {
            fields["clickBars"] = clickBars
            fields["silentBars"] = silentBars
        }
        if let beats { fields["beats"] = beats }
        return fields
    }

    /// What is kept for a piece on the device, after the tempo and the beats: "what,clickBars,silentBars,1" (0 with the
    /// silence off).
    var kept: String { "\(what.rawValue),\(clickBars),\(silentBars),\(silence ? 1 : 0)" }

    /// The pattern kept as `kept` writes it; nil for anything else.
    static func kept(_ parts: [Substring]) -> ClickPattern? {
        guard parts.count == 4, let what = What(rawValue: String(parts[0])), let clicks = Int(parts[1]), let silent = Int(parts[2]),
              bars.contains(clicks), bars.contains(silent), parts[3] == "1" || parts[3] == "0" else { return nil }
        return ClickPattern(what: what, silence: parts[3] == "1", clickBars: clicks, silentBars: silent)
    }
}

/// A bar of the pattern as music-core answers it (`metronome.clicks`), for the metronome clicking on its own: `parts`
/// places to a beat, evenly spaced, each with its level, and which bars click in turn. Empty until it is answered.
struct ClickBar: Equatable, Sendable {
    var parts = 1
    var levels: [Int] = []
    var cycle: [Bool] = [true]

    init() {}

    init(_ answer: ClickBarAnswer) {
        parts = max(1, answer.parts)
        levels = answer.levels
        cycle = answer.cycle
    }
}

/// The pattern over a piece's bars as music-core answers it (`playback.clicks`), for the engine clicking with the
/// notes: each place's tick, its level and whether a full bar starts there, in time order, and which bars click.
struct ClickTrack: Equatable, Sendable {
    var at: [Double]
    var levels: [Int]
    var starts: [Bool]
    var cycle: [Bool] = [true]
    /// Whether the clicks are heard: with «Только видно» only the beats' dots go (`ClickSense`).
    var heard = true
    /// «Только отсчёт»: the clicks fade over the first bar after a count and are silent otherwise (`ClickWhen`).
    var fades = false

    init(at: [Double], levels: [Int], starts: [Bool], cycle: [Bool] = [true]) {
        // The engine reads the three by one index: an answer that is not one for one is cut to what all three have.
        let count = min(at.count, levels.count, starts.count)
        self.at = Array(at.prefix(count))
        self.levels = Array(levels.prefix(count))
        self.starts = Array(starts.prefix(count))
        self.cycle = cycle
    }

    init(_ answer: ClicksAnswer) {
        self.init(at: answer.at, levels: answer.levels, starts: answer.starts, cycle: answer.cycle)
    }
}

/// Which bars click (music-core's "cycle", in turn and round again), read by whoever sounds them: bar `bar` counted
/// from 0 where the clicks start; what comes before the first full bar clicks as that bar does.
enum ClickCycle {
    static func sounds(_ cycle: [Bool], bar: Int) -> Bool {
        cycle.isEmpty || cycle[max(0, bar) % cycle.count]
    }
}

/// How a place of the bar clicks, as music-core numbers it in its answers.
enum ClickLevel: Int, Sendable {
    case silent = 0
    /// A part of a beat.
    case part = 1
    case beat = 2
    /// The bar's first beat.
    case first = 3
}

/// A click's sound by its level (anything but music-core's levels is silent): a sine dying away fast, the first beat
/// higher and a part of a beat quieter. One for the metronome's own clicks and the engine's, on the audio thread: no
/// allocation.
enum ClickSound {
    static let seconds = 0.05
    static let decaySeconds = 0.012

    static func tone(_ level: Int) -> (frequency: Double, gain: Double)? {
        switch ClickLevel(rawValue: level) {
        case .first: (1760, 0.5)
        case .beat: (1320, 0.3)
        case .part: (1320, 0.15)
        case .silent, nil: nil
        }
    }
}
