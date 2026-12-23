import Foundation

/// The clicks the playback engine sounds, on the audio thread: the metronome's with the notes, where music-core's click
/// pattern has them over the piece's bars (`ClickTrack`), and any other click it is told to sound (the count's beats,
/// `CountInRun`). It keeps where the pattern has come to and the clicks still ringing; the engine tells it the time.
struct EngineClicks {
    let sampleRate: Double
    /// The metronome clicking with the notes: the pattern's places, or nil for none.
    private var track: ClickTrack?
    private var cursor = 0
    /// The full bars begun since Play, from 0, for the pattern's bars of clicks and of silence; a lap goes on counting.
    private var bar = -1
    private var ringing: [Click] = []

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
        move(to: position)
    }

    /// The next place that clicks is the first at or after `position`.
    mutating func move(to position: Double) {
        cursor = track.map { firstAtOrAfter($0.at, position) } ?? 0
    }

    /// Play: the pattern's bars are counted from here.
    mutating func restartBars() {
        bar = -1
    }

    /// The pattern's places up to `limit`, each at the frame `frame` gives for its tick: it sounds by its level in a bar
    /// that clicks (`ClickCycle`).
    mutating func schedule(to limit: Double, frame: (Double) -> Int) {
        guard let track else { return }
        while cursor < track.at.count && track.at[cursor] < limit {
            let i = cursor
            cursor += 1
            if track.starts[i] { bar += 1 }
            if ClickCycle.sounds(track.cycle, bar: bar) { sound(track.levels[i], at: frame(track.at[i])) }
        }
    }

    /// One click by its level at a frame of the block.
    mutating func sound(_ level: Int, at frame: Int) {
        guard let tone = ClickSound.tone(level) else { return }
        ringing.append(Click(startAt: frame, age: 0, frequency: tone.frequency, gain: tone.gain))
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
