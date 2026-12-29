import Foundation

/// The count before the music (brief 4.4.16): one full bar of the bar the music starts in, then on from that bar's first
/// beat to the start, so a place from the third eighth of 3/8 is counted «1 2 3 | 1 2» and comes in on 3. The beats are
/// the meter's as the metronome counts them (music-core's `countTicks` and `origin` of each bar, `PlaybackBar`); a start
/// between two of them is counted up to the last beat before it. Pure: the same bars and start give the same count.
struct CountIn: Equatable, Sendable {
    /// A beat of the count.
    struct Beat: Equatable, Sendable {
        /// Ticks from the beat to the start of the music.
        let before: Double
        /// Its number in its bar, from 1.
        let number: Int

        /// How it clicks, as the metronome's beats do: a bar's first one higher.
        var level: ClickLevel { number == 1 ? .first : .beat }
    }

    /// In the order they sound; never empty.
    let beats: [Beat]
    /// A beat's length, and how far into its bar the music starts, in ticks.
    let beatTicks: Double
    let into: Double

    /// The count to a start at `tick`; nil where no bar is known.
    init?(to tick: Double, bars: [PlaybackTimeline.Bar]) {
        guard let bar = bars.last(where: { $0.start <= tick }) ?? bars.first, bar.countTicks > 0 else { return nil }
        let full = bar.beatTicks * bar.beatsPerBar
        let into = max(0, tick - bar.origin)
        func beats(to end: Double) -> [Int] { Array(0..<Int((end / bar.countTicks).rounded(.up))) }
        let counted = beats(to: full).map { Beat(before: full + into - Double($0) * bar.countTicks, number: $0 + 1) }
            + beats(to: into).map { Beat(before: into - Double($0) * bar.countTicks, number: $0 + 1) }
        guard !counted.isEmpty else { return nil }
        self.beats = counted
        beatTicks = bar.countTicks
        self.into = into
    }

    /// How long it lasts, in ticks.
    var length: Double { beats[0].before }

    /// The beat sounding with `left` ticks to the start, as an index into `beats`; nil before the first is heard.
    func sounding(left: Double) -> Int? {
        beats.lastIndex { $0.before >= left }
    }
}

extension PlaybackTimeline {
    /// The count to a start at `tick` as it stands before its first beat: at the tempo the piece has there times `rate`, or
    /// at `beatsPerMinute` of the count's own beats; nil where no bar is known.
    func count(to tick: Double, rate: Double, beatsPerMinute: Int?) -> CountInReport? {
        guard let count = CountIn(to: tick, bars: bars), let written = ticksPerSecond(at: tick) else { return nil }
        let perSecond = beatsPerMinute.map { Double($0) * count.beatTicks / 60 }
            ?? rate * written
        return CountInReport(count: count, left: count.length, ticksPerSecond: perSecond)
    }

    /// The tempo the piece has at `tick`, in ticks a second; nil where it has none.
    func ticksPerSecond(at tick: Double) -> Double? {
        (tempos.last { $0.at <= tick } ?? tempos.first).map { CountedNote.quarter.rawValue * 1_000_000 / $0.microsecondsPerQuarter }
    }
}

/// A count under way in the engine, on the audio thread: how much of it is left and which beat comes next.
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
    /// beat on the way with its frame from here, the first one at or after it. Returns the frames gone and whether the
    /// music starts now.
    mutating func advance(_ available: Int, perFrame: Double, click: (ClickLevel, Int) -> Void) -> (frames: Int, over: Bool) {
        func frames(_ ticks: Double) -> Int { max(0, Int((ticks / perFrame - PlaybackEngine.frameEpsilon).rounded(.up))) }
        let toStart = frames(left)
        let gone = min(available, toStart)
        while next < count.beats.count, frames(left - count.beats[next].before) < gone {
            click(count.beats[next].level, frames(left - count.beats[next].before))
            next += 1
        }
        left -= Double(gone) * perFrame
        return (gone, gone == toStart)
    }
}
