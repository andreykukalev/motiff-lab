import Foundation

/// The count before the music (kit rules, «Отсчёт»): always as long in one meter, two bars where a bar has two or three
/// beats and one where it has more, so a musician knows it by ear. Its last bar is the one the music starts in: from the
/// bar's first beat it is counted whole, from another the music comes in on its beat there, so a place from the third
/// eighth of 3/8 is counted «1 2 3 | 1 2» and comes in on 3. The beats are the meter's as the metronome counts them
/// (music-core's `countTicks` and `origin` of each bar, `PlaybackBar`); a start between two of them is counted up to the
/// last beat before it, and one inside the first beat has the whole count of its bar's start, then «1»: never a click right
/// at the music alone. A beat longer than `PolkaBehavior.countInHalfBeat` clicks quietly in its middle too. Pure: the
/// same bars, start and tempo give the same count.
struct CountIn: Equatable, Sendable {
    /// A beat of the count.
    struct Beat: Equatable, Sendable {
        /// Ticks from the beat to the start of the music.
        let before: Double
        /// Its number in its bar, from 1.
        let number: Int
    }

    /// A click of the count: a beat's, a bar's first one higher, or the quiet one between two beats.
    struct Click: Equatable, Sendable {
        let before: Double
        let level: ClickLevel
    }

    /// In the order they sound; never empty.
    let beats: [Beat]
    let clicks: [Click]
    /// A beat's length, and how far into its bar the music starts, in ticks.
    let beatTicks: Double
    let into: Double
    /// How long its bars are, in ticks.
    let barTicks: Double
    /// Whether it clicks between its beats.
    let halved: Bool

    /// The bars counted in a meter of `beats` beats.
    static func bars(of beats: Int) -> Int {
        beats <= shortBar ? PolkaBehavior.countInBarsShort : PolkaBehavior.countInBarsLong
    }

    /// The most beats of a bar that is counted twice.
    private static let shortBar = 3

    /// The count to a start at `tick` at `ticksPerSecond`; nil where no bar is known.
    init?(to tick: Double, bars: [PlaybackTimeline.Bar], ticksPerSecond: Double) {
        guard let bar = PlaybackTimeline.Bar.at(tick, in: bars), bar.countTicks > 0 else { return nil }
        let beat = bar.countTicks, full = bar.beatTicks * bar.beatsPerBar
        // A start less than a tick into its bar is the bar's.
        let into = tick - bar.origin < 1 ? 0 : tick - bar.origin
        func numbers(to end: Double) -> [Int] { Array(0..<Int((end / beat).rounded(.up))) }
        let whole = numbers(to: full)
        let last = into > 0 ? into : full
        let before = Self.bars(of: whole.count) - (into > 0 && into < beat ? 0 : 1)
        let counted = (0..<max(0, before)).reversed().flatMap { bar in
            whole.map { Beat(before: last + Double(bar + 1) * full - Double($0) * beat, number: $0 + 1) }
        } + numbers(to: last).map { Beat(before: last - Double($0) * beat, number: $0 + 1) }
        guard !counted.isEmpty else { return nil }
        let halved = beat / ticksPerSecond > PolkaBehavior.countInHalfBeat + Self.rounding
        beats = counted
        clicks = counted.flatMap { now -> [Click] in
            let half = now.before - beat / 2
            return [Click(before: now.before, level: now.number == 1 ? .first : .beat)]
                + (halved && half > 0 ? [Click(before: half, level: .part)] : [])
        }
        beatTicks = beat
        self.into = into
        barTicks = full
        self.halved = halved
    }

    /// Rounding slack, in seconds: a beat of a second is no longer than one.
    private static let rounding = 1e-6

    /// How long it lasts, in ticks.
    var length: Double { beats[0].before }

    /// Whether the music comes in inside the last bar counted, on the beat after the last one, rather than at a new bar.
    var entersInside: Bool { into > 0 }

    /// The beat sounding with `left` ticks to the start, as an index into `beats`; nil before the first is heard.
    func sounding(left: Double) -> Int? {
        beats.lastIndex { $0.before >= left }
    }
}

extension PlaybackTimeline.Bar {
    /// The bar that holds `tick`, the first one for a tick before it.
    static func at(_ tick: Double, in bars: [Self]) -> Self? {
        bars.last { $0.start <= tick } ?? bars.first
    }
}

extension PlaybackTimeline {
    /// The count to a start at `tick` as it stands before its first beat: at the tempo the piece has there times `rate`, or
    /// at `beatsPerMinute` of the count's own beats; nil where no bar is known.
    func count(to tick: Double, rate: Double, beatsPerMinute: Int?) -> CountInReport? {
        guard let bar = Bar.at(tick, in: bars), let written = ticksPerSecond(at: tick) else { return nil }
        let perSecond = beatsPerMinute.map { Double($0) * bar.countTicks / 60 } ?? rate * written
        guard let count = CountIn(to: tick, bars: bars, ticksPerSecond: perSecond) else { return nil }
        return CountInReport(count: count, left: count.length, ticksPerSecond: perSecond)
    }

    /// The tempo the piece has at `tick`, in ticks a second; nil where it has none.
    func ticksPerSecond(at tick: Double) -> Double? {
        (tempos.last { $0.at <= tick } ?? tempos.first).map { CountedNote.quarter.rawValue * 1_000_000 / $0.microsecondsPerQuarter }
    }
}

/// A count under way in the engine, on the audio thread: how much of it is left and which click comes next.
struct CountInRun: Equatable, Sendable {
    let count: CountIn
    /// Ticks to the start of the music; past it by less than a frame once it starts.
    private(set) var left: Double
    private var next = 0

    init(_ count: CountIn) {
        self.count = count
        left = count.length
    }

    /// Goes on by at most `available` frames of `perFrame` ticks, stopping at the start of the music; hands `click` each
    /// click on the way with its frame from here, the first one at or after it. Returns the frames gone and whether the
    /// music starts now.
    mutating func advance(_ available: Int, perFrame: Double, click: (ClickLevel, Int) -> Void) -> (frames: Int, over: Bool) {
        func frames(_ ticks: Double) -> Int { max(0, Int((ticks / perFrame - PlaybackEngine.frameEpsilon).rounded(.up))) }
        let toStart = frames(left)
        let gone = min(available, toStart)
        while next < count.clicks.count, frames(left - count.clicks[next].before) < gone {
            click(count.clicks[next].level, frames(left - count.clicks[next].before))
            next += 1
        }
        left -= Double(gone) * perFrame
        return (gone, gone == toStart)
    }
}
