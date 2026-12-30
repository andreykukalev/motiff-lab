import Foundation

/// The clicks the playback engine sounds, on the audio thread: the metronome's with the notes, where music-core's click
/// pattern has them over the piece's bars (`ClickTrack`), and any other click it is told to sound (the count's beats,
/// `CountInRun`). While the metronome clicks with the notes it also tells each beat of the meter as it comes (`ClickBeat`),
/// for the dots at the top. It keeps where the pattern has come to and the clicks still ringing; the engine tells it the time.
struct EngineClicks {
    let sampleRate: Double
    /// The metronome clicking with the notes: the pattern's places, or nil for none.
    private var track: ClickTrack?
    private var cursor = 0
    /// The full bars begun since Play, from 0, for the pattern's bars of clicks and of silence; a lap goes on counting.
    private var bar = -1
    private var ringing: [Click] = []
    /// The beats of the piece's bars, in time order, whatever the pattern clicks, and the next one.
    private var beats: [(at: Double, index: Int, of: Int)] = []
    private var beatCursor = 0
    private var told: [EngineReport] = []
    /// Whether clicks are heard, the count's too; the last track's word holds while there is none.
    private var heard = true
    /// «Только отсчёт» after a count: the ticks it fades over and those of them still to come.
    private var fading: (over: Double, left: Double)?

    /// The loudest click of the music after a count that fades («Только отсчёт»).
    private static let fadeFrom = 0.6
    /// Slack, in ticks: the bar after the fade does not click, though the music began up to a frame late and a repeat goes
    /// round up to a frame late.
    private static let rounding = 1.0

    private struct Click {
        var startAt: Int
        var age: Int
        var frequency: Double
        var gain: Double
    }

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
    }

    /// Another pattern, or none, from `position` on.
    mutating func set(_ next: ClickTrack?, at position: Double) {
        track = next
        if let next { heard = next.heard }
        move(to: position)
    }

    /// The bars of another timeline, up to `end`; the engine says where it stands next (`move`).
    mutating func set(bars: [PlaybackTimeline.Bar], end: Double) {
        beats = bars.indices.flatMap { i -> [(at: Double, index: Int, of: Int)] in
            let bar = bars[i], next = i + 1 < bars.count ? bars[i + 1].start : end
            guard bar.countTicks > 0 else { return [] }
            let first = Int(((bar.start - bar.origin) / bar.countTicks).rounded(.up))
            let after = Int(((next - bar.origin) / bar.countTicks).rounded(.up))
            let of = Int((bar.beatTicks * bar.beatsPerBar / bar.countTicks).rounded(.up))
            return (first..<max(first, after)).map { (bar.origin + Double($0) * bar.countTicks, $0, of) }
        }
    }

    /// The next place that clicks, and the next beat, is the first at or after `position`.
    mutating func move(to position: Double) {
        cursor = track.map { firstAtOrAfter($0.at, position) } ?? 0
        beatCursor = beats.firstIndex { $0.at >= position } ?? beats.count
    }

    /// Play: the pattern's bars are counted from here.
    mutating func restartBars() {
        bar = -1
        fading = nil
    }

    /// The music starts after a count: «Только отсчёт» fades over its first `ticks`, as they are played.
    mutating func fade(over ticks: Double) {
        fading = (ticks, ticks)
    }

    /// The beats reached since the last call, each with its frame.
    mutating func takeBeats() -> [EngineReport] {
        defer { told.removeAll(keepingCapacity: true) }
        return told
    }

    /// The pattern's places from `start` up to `limit` as they are played, each at the frame of the block `frame` gives for its tick: it
    /// sounds by its level in a bar that clicks (`ClickCycle`). The beats there are told with their frames from `block` on.
    mutating func schedule(from start: Double, to limit: Double, block: Int, frame: (Double) -> Int) {
        defer { fading?.left -= limit - start }
        guard let track else { return }
        while true {
            let place = cursor < track.at.count ? track.at[cursor] : .infinity
            let beat = beatCursor < beats.count ? beats[beatCursor].at : .infinity
            let next = min(place, beat)
            guard next < limit else { return }
            let gain = track.fades ? fadeGain(after: next - start) : 1
            // A place first: a bar that starts here is this beat's bar already.
            if place <= beat {
                if track.starts[cursor] { bar += 1 }
                if ClickCycle.sounds(track.cycle, bar: bar) { sound(track.levels[cursor], at: frame(place), gain: gain) }
                cursor += 1
            } else {
                let sounds = gain > 0 && ClickCycle.sounds(track.cycle, bar: bar)
                told.append(.beat(ClickBeat(index: beats[beatCursor].index, of: beats[beatCursor].of, sounds: sounds), frame: block + frame(beat)))
                beatCursor += 1
            }
        }
    }

    /// How loud a click `ticks` further on is while it fades; 0 once it has, and where nothing was counted.
    private func fadeGain(after ticks: Double) -> Double {
        guard let fading, fading.left - ticks > Self.rounding else { return 0 }
        return Self.fadeFrom * (fading.left - ticks) / fading.over
    }

    /// One click by its level at a frame of the block, `gain` as loud as it is.
    mutating func sound(_ level: Int, at frame: Int, gain: Double = 1) {
        guard heard, gain > 0, let tone = ClickSound.tone(level) else { return }
        ringing.append(Click(startAt: frame, age: 0, frequency: tone.frequency, gain: tone.gain * gain))
    }

    /// Adds the clicks to a block.
    mutating func render(_ out: UnsafeMutablePointer<Float>, _ frames: Int) {
        let length = Int((ClickSound.seconds * sampleRate).rounded())
        let decay = 1 / (ClickSound.decaySeconds * sampleRate)
        var kept = 0
        for c in ringing.indices {
            var click = ringing[c]
            let omega = 2 * Double.pi * click.frequency / sampleRate
            var age = click.age
            var i = click.startAt
            while i < frames && age < length {
                out[i] += Float(sin(omega * Double(age)) * exp(-Double(age) * decay) * click.gain)
                i += 1
                age += 1
            }
            if age < length {
                click.age = age
                click.startAt = 0
                ringing[kept] = click
                kept += 1
            }
        }
        ringing.removeSubrange(kept...)
    }
}
