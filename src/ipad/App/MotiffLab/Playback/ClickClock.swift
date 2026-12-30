import AVFoundation
import Foundation
import QuartzCore

/// What the render thread and the screen share: the tempo, the bar as the click pattern has it, the place sounding now,
/// and the count that goes before the bars (a take's, brief 4.4.16). The metronome's, and the one a take's click and
/// count are heard by (TakeClicks).
final class ClickClock: @unchecked Sendable {
    /// Where a count before the bars stands.
    enum Counting: Equatable, Sendable {
        /// None goes, or it was stopped before its end.
        case none
        case under(CountInReport)
        /// It came to its end: the bars sound, or nothing does.
        case over
    }

    private let lock = NSLock()
    /// The sound's frames a second, set as the clock's engine is made (`makeEngine`).
    private var rate = 48000.0
    private var bpm = 80.0
    /// The bar's places and which bars click, as music-core answers the pattern (`ClickBar`): nothing clicks before
    /// it is answered.
    private var bar = ClickBar()
    private var running = false
    /// Frames into the place sounding now, and that place counted from the start.
    private var phase = 0.0
    private var count = 0
    /// The count under way: its run, how fast it goes, and how far into the bars they start after it, in seconds, or nil
    /// for silence.
    private var before: (run: CountInRun, ticksPerSecond: Double, then: Double?)?
    private var counted = false
    /// The count's click still sounding, by its level and its age in frames.
    private var ringing: (level: ClickLevel, age: Double)?

    /// Whether the bars are heard, or go in silence for the dots alone («Только видно»). A count always is.
    private var heard = true
    /// Where the bars stood as the last block began, and when; nil until they sound.
    private var begun: (at: CFTimeInterval, place: Double)?

    /// The longest a beat is read on from the last block: an older one means the sound stopped.
    private static let readsAhead = 0.25

    /// Whether it was given no bar yet.
    var barless: Bool {
        lock.lock()
        defer { lock.unlock() }
        return bar.levels.isEmpty
    }

    /// The beat of the bars that sounds at `time`; nil before their first one and while a count goes.
    func beat(at time: CFTimeInterval) -> ClickBeat? {
        lock.lock()
        defer { lock.unlock() }
        guard running, before == nil, let begun, !bar.levels.isEmpty else { return nil }
        let place = begun.place + min(time - begun.at, Self.readsAhead) * rate / framesPerPlace
        guard place >= 0 else { return nil }
        let at = Int(place), places = bar.levels.count
        return ClickBeat(index: at % places / bar.parts, of: places / bar.parts, sounds: ClickCycle.sounds(bar.cycle, bar: at / places))
    }

    var beat: Int {
        lock.lock()
        defer { lock.unlock() }
        return running && !bar.levels.isEmpty ? count % bar.levels.count / bar.parts : -1
    }

    /// Whether it has anything to sound: the bars, or a count.
    var goes: Bool {
        lock.lock()
        defer { lock.unlock() }
        return running
    }

    /// Where the count stands, at the frame the clock renders next.
    var counting: Counting {
        lock.lock()
        defer { lock.unlock() }
        guard let before else { return counted ? .over : .none }
        return .under(CountInReport(count: before.run.count, left: before.run.left, ticksPerSecond: before.ticksPerSecond))
    }

    /// The frames a place of the bar lasts. Read under the lock.
    private var framesPerPlace: Double { rate * 60 / max(1, bpm) / Double(bar.parts) }

    /// How far into its bars the clock is, in seconds, counted from the bar it started at.
    var seconds: Double {
        lock.lock()
        defer { lock.unlock() }
        return (Double(count) * framesPerPlace + phase) / rate
    }

    /// Clicks the bars of `bar` at `bpm` from `seconds` into them, as `seconds` counts.
    func start(_ bar: ClickBar, bpm: Double, at seconds: Double) {
        lock.lock()
        defer { lock.unlock() }
        self.bar = bar
        self.bpm = bpm
        endCount()
        go(to: seconds)
        running = true
    }

    /// Counts first; then the bars go on from `then` seconds into them, or nothing sounds (nil).
    func start(_ report: CountInReport, then: Double?) {
        lock.lock()
        defer { lock.unlock() }
        endCount()
        before = (CountInRun(report.count), report.ticksPerSecond, then)
        running = true
    }

    /// Another bar of clicks, from its first beat.
    func take(_ bar: ClickBar) {
        lock.lock()
        defer { lock.unlock() }
        self.bar = bar
        go(to: 0)
    }

    func hear(_ heard: Bool) {
        lock.lock()
        defer { lock.unlock() }
        self.heard = heard
    }

    /// Another tempo, from the place sounding on.
    func change(bpm: Double) {
        lock.lock()
        defer { lock.unlock() }
        self.bpm = bpm
    }

    /// The bars from their first beat, at `bpm`, while `running`; a count before them ends.
    func restart(bpm: Double, running: Bool) {
        lock.lock()
        defer { lock.unlock() }
        self.bpm = bpm
        endCount()
        go(to: 0)
        self.running = running
    }

    func stop() {
        lock.lock()
        endCount()
        running = false
        lock.unlock()
    }

    private func endCount() {
        before = nil
        counted = false
    }

    private func go(to seconds: Double) {
        let frames = max(0, seconds) * rate
        begun = nil
        count = Int(frames / framesPerPlace)
        phase = frames - Double(count) * framesPerPlace
    }

    /// A block is rendered from here, heard from `time` on. On the audio thread, under the lock.
    func begin(at time: CFTimeInterval) {
        begun = running && before == nil ? (time, Double(count) + phase / framesPerPlace) : nil
    }

    /// The next frame of the clicks; the clock goes on by it. On the audio thread, under the lock.
    func sample() -> Float {
        var sample = 0.0
        if before != nil {
            advanceCount()
        } else if running, !bar.levels.isEmpty {
            // The bar's places are music-core's (`ClickBar`): this only sounds each by its level, in the bars that click.
            let places = bar.levels.count
            if heard, ClickCycle.sounds(bar.cycle, bar: count / places) { sample += click(bar.levels[count % places], age: phase) }
            phase += 1
            if phase >= framesPerPlace {
                phase -= framesPerPlace
                count += 1
            }
        }
        if let ringing {
            sample += click(ringing.level.rawValue, age: ringing.age)
            self.ringing = ringing.age + 1 < ClickSound.seconds * rate ? (ringing.level, ringing.age + 1) : nil
        }
        return Float(sample)
    }

    /// The count goes on by one frame; at its end the bars start, or the clock stands.
    private func advanceCount() {
        guard var now = before else { return }
        let step = now.run.advance(1, perFrame: now.ticksPerSecond / rate) { level, _ in ringing = (level, 0) }
        before = now
        guard step.over else { return }
        endCount()
        counted = true
        go(to: now.then ?? 0)
        running = now.then != nil
    }

    private func click(_ level: Int, age: Double) -> Double {
        guard age < ClickSound.seconds * rate, let tone = ClickSound.tone(level) else { return 0 }
        return sin(2 * Double.pi * tone.frequency / rate * age) * exp(-age / (ClickSound.decaySeconds * rate)) * tone.gain
    }

    /// An engine that sounds the clock's clicks, and tells it its frames a second.
    @MainActor
    func makeEngine() throws -> AVAudioEngine {
        let engine = AVAudioEngine()
        let hardware = engine.outputNode.outputFormat(forBus: 0).sampleRate
        let rate = hardware > 0 ? hardware : 48000
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else {
            throw NSError(domain: "ClickClock", code: 1)
        }
        lock.lock()
        self.rate = rate
        lock.unlock()
        let node = Self.node(format: format, clock: self)
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        return engine
    }

    /// The node that renders the clicks. It is made outside the main actor: its block runs on the audio thread.
    nonisolated private static func node(format: AVAudioFormat, clock: ClickClock) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let first = buffers.first, let data = first.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            clock.lock.lock()
            defer { clock.lock.unlock() }
            clock.begin(at: CACurrentMediaTime())
            for frame in 0..<Int(frameCount) { data[frame] = clock.sample() }
            for other in buffers.dropFirst() {
                other.mData?.copyMemory(from: data, byteCount: Int(other.mDataByteSize))
            }
            return noErr
        }
    }
}
