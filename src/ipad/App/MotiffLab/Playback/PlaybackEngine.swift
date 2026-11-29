import Foundation

// The playback engine for the audio thread (decision records 0019 section 2.1 and 0007): the one engine that runs; the
// web app's AudioWorklet engine it was ported from is archived with the web (docs/web-archive.md). It owns
// musical time: it advances a canonical tick position frame by frame through the tempo map, so loops wrap on the exact
// frame, tempo changes apply at the exact tick, and the main thread cannot delay a note. It renders the sampled piano
// and a synthesised metronome. The pedal is already in the notes' lengths: music-core's playback score holds a note
// for as long as the pedal holds it.
//
// It has no AVFoundation dependency, so the tests run it directly; `Player` runs it inside an AVAudioSourceNode.
// It is not thread-safe: `Player` hands it messages on the audio thread, before each block.

let ticksPerQuarter = 480.0

enum TransportState: String, Sendable {
    case stopped
    case playing
}

/// A sample of the piano: the note it was recorded at, its tuning correction, and mono PCM from just before its attack.
struct SampleRegion: Sendable {
    var pitch: Int
    var tuneCents: Double
    var data: [Float]
    var sampleRate: Double
}

/// A note of a playback score, in canonical ticks.
struct PlaybackNote: Sendable, Equatable {
    var onset: Double
    var duration: Double
    var pitch: Int
    var velocity: Int
    var track: Int = 0
}

/// The playback score's time: tempos, beats and bars, from music-core (`playback`).
struct PlaybackTimeline: Sendable {
    struct Tempo: Sendable { var at: Double; var microsecondsPerQuarter: Double }
    struct Beat: Sendable { var at: Double; var downbeat: Bool }
    struct Bar: Sendable { var start: Double; var beatTicks: Double; var beatsPerBar: Double }

    /// The first tempo is at tick 0.
    var tempos: [Tempo]
    var beats: [Beat]
    var bars: [Bar]
    var end: Double
}

/// One pass of an alternating loop: the sources that play and the tick range [start, end) they loop over.
struct LoopPass: Sendable {
    var ids: [String]
    var start: Double
    var end: Double
}

enum EngineMessage: Sendable {
    case samples([SampleRegion])
    case timeline(PlaybackTimeline)
    /// The same piece's timeline again, its times changed (a tempo set, a correction): what plays, the place and the loop
    /// carry on, where `timeline` starts a piece anew.
    case retime(PlaybackTimeline)
    case source(id: String, notes: [PlaybackNote])
    case removeSource(String)
    case activeSources([String])
    case play
    case pause
    case seek(Double)
    case rate(Double)
    /// A loop over a range; `once` plays it through once and stops at its end, back at its start (the circle's scale).
    case loop(start: Double, end: Double, once: Bool = false)
    case loopOff
    case alternate([LoopPass])
    case metronome(Bool)
    case tracks(muted: Set<Int>, soloed: Set<Int>)
    case noteOn(pitch: Int, velocity: Int)
    case noteOff(pitch: Int)
    /// A playhead dragged while stopped (#495 UX-09): the position goes from one tick to the other, and the notes whose starts
    /// it passed sound, forward or back.
    case scrub(from: Double, to: Double)
    /// The drag let go: the notes it sounded fade.
    case scrubEnd
}

struct PositionReport: Sendable, Equatable {
    /// Canonical tick at the start of `frame`.
    var tick: Double
    var state: TransportState
    /// The frame the tick belongs to, counted from the engine's first block; -1 when reported between blocks.
    var frame: Int
    /// Ticks per second at the current tempo and rate; 0 when not playing.
    var ticksPerSecond: Double
    var loopStart: Double
    var loopEnd: Double
    /// The pass of an alternating loop that is playing, from 0; -1 when the engine is not alternating.
    var pass: Int
}

enum EngineReport: Sendable, Equatable {
    case position(PositionReport)
    case ended(tick: Double)
}

final class PlaybackEngine {
    static let minRate = 0.25
    static let maxRate = 1.5
    static let maxVoices = 96
    /// Notes the player strikes by hand: they sound at once, over playback or without it, until released.
    static let liveSource = "live"
    private static let liveTrack = -1

    private static let attackFrames = 32.0
    private static let releaseSeconds = 0.12
    private static let clickSeconds = 0.05
    private static let silence: Float = 1e-4
    private static let masterGain: Float = 0.55
    /// Rounding slack, in frames, so an event exactly on a frame is not pushed to the next one by float error.
    private static let frameEpsilon = 1e-6

    let sampleRate: Double
    var reportInterval: Int

    private var regionByPitch = [SampleRegion?](repeating: nil, count: 128)
    private var stepByPitch = [Double](repeating: 0, count: 128)
    private var sources: [String: Source] = [:]
    private var active: [String] = []
    private var timeline: Timeline?

    private(set) var transportState = TransportState.stopped
    private var position = 0.0
    private var rate = 1.0
    private var loopStart = 0.0
    private var loopEnd = 0.0
    /// The loop plays its range once and stops at its end, back at its start, rather than going round.
    private var loopOnce = false
    private var passes: [LoopPass]?
    private var pass = -1
    private var metronome = false
    private var muted = Set<Int>()
    private var soloed = Set<Int>()

    private var beatCursor = 0

    private var voices: [Voice] = []
    private var clicks: [Click] = []
    private var voiceOrder = 0
    private let releaseFactor: Float
    private var framesSinceReport = 0
    private var blockFrame: Int?
    private var blockOffset = 0
    private var reports: [EngineReport] = []
    /// Frames rendered so far: the audio clock a drag's moves are timed by.
    private var rendered = 0
    /// When the held playhead last moved (`rendered` then), or nil when no drag is under way: its next move is its first.
    private var scrubbedAt: Int?
    /// The fewest frames between two moves of this drag: about a frame of the view's screen (scrub).
    private var scrubGap = Int.max

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        reportInterval = Int((sampleRate / 30).rounded())
        releaseFactor = Float(exp(-1 / (Self.releaseSeconds * sampleRate)))
        reports.reserveCapacity(16)
        voices.reserveCapacity(Self.maxVoices + 1)
    }

    var tick: Double { position }
    var voiceCount: Int { voices.count }

    /// Reports since the last call: positions about 30 times a second, state changes, the end.
    func takeReports() -> [EngineReport] {
        let taken = reports
        reports.removeAll(keepingCapacity: true)
        return taken
    }

    func handle(_ message: EngineMessage) {
        switch message {
        case .samples(let regions):
            setSamples(regions)
        case .timeline(let timeline):
            setTimeline(timeline)
        case .retime(let timeline):
            retime(timeline)
        case .source(let id, let notes):
            setSource(id, notes)
        case .removeSource(let id):
            sources[id] = nil
            active.removeAll { $0 == id }
            release(at: 0) { $0.sourceId == id }
        case .activeSources(let ids):
            stopAlternating()
            setActive(ids)
        case .play:
            play()
        case .pause:
            pause()
        case .seek(let tick):
            seek(tick)
        case .rate(let value):
            rate = min(Self.maxRate, max(Self.minRate, value))
            requestReport()
        case .loop(let start, let end, let once):
            stopAlternating()
            setLoop(start, end)
            loopOnce = once && hasLoop
        case .loopOff:
            stopAlternating()
            loopOnce = false
            loopStart = 0
            loopEnd = 0
            requestReport()
        case .alternate(let passes):
            alternate(passes)
        case .metronome(let on):
            metronome = on
        case .tracks(let muted, let soloed):
            self.muted = muted
            self.soloed = soloed
            release(at: 0) { $0.sourceId != Self.liveSource && !self.isAudible($0.track) }
        case .noteOn(let pitch, let velocity):
            if (0..<128).contains(pitch) {
                startVoice(Self.liveSource, pitch, min(127, max(1, velocity)), Self.liveTrack, .infinity, 0)
            }
        case .noteOff(let pitch):
            release(at: 0) { $0.sourceId == Self.liveSource && $0.pitch == pitch }
        case .scrub(let from, let to):
            scrub(from: from, to: to)
        case .scrubEnd:
            release(at: 0) { $0.sourceId == Self.scrubSource }
            scrubbedAt = nil
        }
    }

    /// Renders one block into `left` (and copies it to `right`), overwriting them. Reports are stamped with
    /// `blockFrame` plus the offset in the block.
    func render(_ left: UnsafeMutablePointer<Float>, _ right: UnsafeMutablePointer<Float>?, frames: Int, blockFrame: Int) {
        var done = 0
        self.blockFrame = blockFrame
        while done < frames {
            blockOffset = done
            switch transportState {
            case .playing: done += advancePlaying(done, frames - done)
            case .stopped: done = frames
            }
        }

        left.update(repeating: 0, count: frames)
        renderVoices(left, frames)
        renderClicks(left, frames)
        for i in 0..<frames {
            left[i] *= Self.masterGain
        }
        right?.update(from: left, count: frames)
        self.blockFrame = nil
        rendered += frames

        framesSinceReport += frames
        if framesSinceReport >= reportInterval {
            framesSinceReport -= reportInterval
            report(frame: blockFrame + frames)
        }
    }

    /// Renders `frames` frames in blocks of `block` and returns them: for tests.
    func render(frames: Int, block: Int = 128, startFrame: Int = 0) -> [Float] {
        var out = [Float](repeating: 0, count: frames)
        var left = [Float](repeating: 0, count: block)
        var at = 0
        while at < frames {
            let count = min(block, frames - at)
            left.withUnsafeMutableBufferPointer { render($0.baseAddress!, nil, frames: count, blockFrame: startFrame + at) }
            out.replaceSubrange(at..<(at + count), with: left[0..<count])
            at += count
        }
        return out
    }

    // MARK: - Messages

    private func setSamples(_ regions: [SampleRegion]) {
        for pitch in 0..<128 {
            var best: SampleRegion?
            for region in regions where best == nil || abs(region.pitch - pitch) < abs(best!.pitch - pitch) {
                best = region
            }
            regionByPitch[pitch] = best
            if let best {
                // The sample's own rate against the output's: a sample decoded at 44.1 kHz plays in tune at 48 kHz.
                stepByPitch[pitch] = pow(2, (Double(pitch - best.pitch) * 100 + best.tuneCents) / 1200) * best.sampleRate / sampleRate
            } else {
                stepByPitch[pitch] = 0
            }
        }
    }

    private static func timeline(of message: PlaybackTimeline) -> Timeline {
        var timeline = Timeline(
            tempoTicks: message.tempos.map { $0.at },
            tempoUspq: message.tempos.map { $0.microsecondsPerQuarter },
            beatTicks: message.beats.map { $0.at },
            beatDown: message.beats.map { $0.downbeat },
            end: message.end
        )
        if timeline.tempoTicks.isEmpty {
            timeline.tempoTicks = [0]
            timeline.tempoUspq = [500_000]
        }
        return timeline
    }

    private func setTimeline(_ message: PlaybackTimeline) {
        timeline = Self.timeline(of: message)
        stopAlternating()
        release(at: 0) { _ in true }
        scrubbedAt = nil
        transportState = .stopped
        position = 0
        loopStart = 0
        loopEnd = 0
        loopOnce = false
        relocate(chase: false)
        requestReport()
    }

    /// The piece's timeline anew while it stays open (v1.7.1: a tempo set stopped the music and sent it back to the start):
    /// the position, playing or not, the loop and an alternating loop stay, as far as the new end allows; the times in
    /// seconds and the beats follow the new tempos. The notes sent next take their place (`setSource`).
    private func retime(_ message: PlaybackTimeline) {
        let next = Self.timeline(of: message)
        timeline = next
        position = min(position, next.end)
        if hasLoop { setLoop(loopStart, loopEnd) }
        if let given = passes {
            passes = given.map { LoopPass(ids: $0.ids, start: min($0.start, next.end), end: min($0.end, next.end)) }
        }
        relocate(chase: false)
        requestReport()
    }

    private func setSource(_ id: String, _ notes: [PlaybackNote]) {
        let ordered = notes.sorted { $0.onset < $1.onset }
        let source = Source(notes: ordered, cursor: firstAtOrAfter(ordered.map { $0.onset }, position))
        sources[id] = source
        release(at: 0) { $0.sourceId == id }
        if transportState == .playing && active.contains(id) {
            chase(id)
        }
    }

    /// A/B switching and layering: the position is kept, and notes already sounding in a newly active source are struck.
    private func setActive(_ ids: [String]) {
        let next = ids.filter { sources[$0] != nil }
        let added = next.filter { !active.contains($0) }
        active = next
        release(at: 0) { $0.sourceId != Self.liveSource && !next.contains($0.sourceId) }
        for id in added {
            sources[id]!.cursor = firstAtOrAfter(sources[id]!.onsets, position)
            if transportState == .playing {
                chase(id)
            }
        }
    }

    private func play() {
        guard let timeline, transportState == .stopped else { return }
        // What a drag sounded gives way to the piece: playback starts clean.
        release(at: 0) { $0.sourceId == Self.scrubSource }
        scrubbedAt = nil

        if hasLoop && (position < loopStart || position >= loopEnd) {
            position = loopStart
        } else if position >= timeline.end {
            position = 0
        }
        relocate(chase: false)
        transportState = .playing
        for id in active {
            chase(id)
        }
        requestReport()
    }

    private func pause() {
        guard transportState != .stopped else { return }
        transportState = .stopped
        release(at: 0) { $0.sourceId != Self.liveSource }
        scrubbedAt = nil
        requestReport()
    }

    private func seek(_ tick: Double) {
        position = min(max(0, tick), timeline?.end ?? 0)
        release(at: 0) { $0.sourceId != Self.liveSource }
        scrubbedAt = nil
        relocate(chase: transportState == .playing)
        requestReport()
    }

    private func setLoop(_ start: Double, _ end: Double) {
        let limit = timeline?.end ?? 0
        let from = min(max(0, start), limit)
        let to = min(max(0, end), limit)
        if to <= from {
            loopStart = 0
            loopEnd = 0
        } else {
            loopStart = from
            loopEnd = to
        }
        requestReport()
    }

    /// Starts an alternating loop at its first pass: that pass's sources play over its range, then the next pass
    /// starts on the same frame. A loop, a loop off, a choice of sources or a new timeline ends it.
    private func alternate(_ given: [LoopPass]) {
        let limit = timeline?.end ?? 0
        let kept = given
            .map { LoopPass(ids: $0.ids, start: min(max(0, $0.start), limit), end: min(max(0, $0.end), limit)) }
            .filter { $0.end > $0.start }
        guard let first = kept.first else {
            stopAlternating()
            loopStart = 0
            loopEnd = 0
            requestReport()
            return
        }

        loopOnce = false
        passes = kept
        pass = 0
        active = first.ids.filter { sources[$0] != nil }
        loopStart = first.start
        loopEnd = first.end
        seek(first.start)
    }

    private func stopAlternating() {
        passes = nil
        pass = -1
    }

    // MARK: - Time

    private var hasLoop: Bool { loopEnd > loopStart }

    private func isAudible(_ track: Int) -> Bool {
        !muted.contains(track) && (soloed.isEmpty || soloed.contains(track))
    }

    private func tempoIndex(_ tick: Double) -> Int {
        max(0, lastAtOrBefore(timeline!.tempoTicks, tick))
    }

    private func ticksPerFrame(_ tempoIndex: Int) -> Double {
        ticksPerQuarter * rate * 1e6 / (timeline!.tempoUspq[tempoIndex] * sampleRate)
    }

    /// Points every cursor at the position; with chase, strikes notes already sounding there.
    private func relocate(chase strike: Bool) {
        for id in sources.keys {
            sources[id]!.cursor = firstAtOrAfter(sources[id]!.onsets, position)
            if strike && active.contains(id) {
                chase(id)
            }
        }
        beatCursor = timeline.map { firstAtOrAfter($0.beatTicks, position) } ?? 0
    }

    /// Strikes the notes of a source that began before the position and still sound, so a switch or seek is not silent.
    private func chase(_ id: String) {
        guard let source = sources[id] else { return }
        for note in source.notes[0..<source.cursor] {
            let end = note.onset + note.duration
            if note.onset < position && end > position && isAudible(note.track) {
                startVoice(id, note.pitch, note.velocity, note.track, end, 0)
            }
        }
    }

    /// Plays up to `available` frames, stopping early at a tempo change, the loop end or the end of the piece.
    private func advancePlaying(_ offset: Int, _ available: Int) -> Int {
        let timeline = timeline!
        let tempo = tempoIndex(position)
        let perFrame = ticksPerFrame(tempo)
        let nextTempo = tempo + 1 < timeline.tempoTicks.count ? timeline.tempoTicks[tempo + 1] : .infinity
        let looping = hasLoop && position < loopEnd
        let stop = looping ? loopEnd : timeline.end
        let boundary = min(nextTempo, stop)

        let toBoundary = framesUntil(boundary, perFrame)
        let frames = min(available, toBoundary)
        let until = position + Double(frames) * perFrame
        let limit = min(until, boundary)

        scheduleNotes(offset, perFrame, limit)
        scheduleBeats(offset, perFrame, limit)
        scheduleReleases(offset, perFrame, until)

        if frames < toBoundary {
            position = until
            return frames
        }

        // The block reached the boundary; carry the overshoot (under one frame) across it.
        let overshoot = max(0, until - boundary)
        if boundary == nextTempo && boundary < stop {
            position = boundary + overshoot * (ticksPerFrame(tempo + 1) / perFrame)
        } else if looping && !loopOnce {
            release(at: offset + frames) { $0.sourceId != Self.liveSource }
            let alternating = passes != nil
            if let passes {
                pass = (pass + 1) % passes.count
                let next = passes[pass]
                active = next.ids.filter { sources[$0] != nil }
                loopStart = next.start
                loopEnd = next.end
            }
            position = loopStart
            relocate(chase: false)
            position += overshoot * (ticksPerFrame(tempoIndex(loopStart)) / perFrame)
            if alternating {
                blockOffset = offset + frames
                requestReport()
            }
        } else {
            transportState = .stopped
            reports.append(.ended(tick: timeline.end))
            position = hasLoop ? loopStart : 0
            relocate(chase: false)
            blockOffset = offset + frames
            requestReport()
        }
        return frames
    }

    /// Whole frames from the position to the first frame at or after a tick.
    private func framesUntil(_ tick: Double, _ perFrame: Double) -> Int {
        if tick == .infinity { return Int.max }
        return max(0, Int(((tick - position) / perFrame - Self.frameEpsilon).rounded(.up)))
    }

    private func scheduleNotes(_ offset: Int, _ perFrame: Double, _ limit: Double) {
        for id in active {
            guard var source = sources[id] else { continue }
            while source.cursor < source.notes.count && source.notes[source.cursor].onset < limit {
                let note = source.notes[source.cursor]
                source.cursor += 1
                if !isAudible(note.track) { continue }
                let frame = offset + framesUntil(note.onset, perFrame)
                startVoice(id, note.pitch, note.velocity, note.track, note.onset + note.duration, frame)
            }
            sources[id] = source
        }
    }

    private func scheduleBeats(_ offset: Int, _ perFrame: Double, _ limit: Double) {
        guard let timeline else { return }
        while beatCursor < timeline.beatTicks.count && timeline.beatTicks[beatCursor] < limit {
            let i = beatCursor
            beatCursor += 1
            if metronome {
                startClick(offset + framesUntil(timeline.beatTicks[i], perFrame), accent: timeline.beatDown[i])
            }
        }
    }

    private func scheduleReleases(_ offset: Int, _ perFrame: Double, _ until: Double) {
        for i in voices.indices where !voices[i].released && voices[i].endTick < until {
            let frame = offset + framesUntil(voices[i].endTick, perFrame)
            voices[i].releaseAt = max(frame, voices[i].startAt)
            voices[i].released = true
        }
    }

    // MARK: - Voices

    /// Starts a voice at a frame of the block, or of a later block for a frame past this one's end (a drag's later starts).
    /// It is released at `endTick` while playing, or, with `hold`, that many frames after it starts, counted down block by
    /// block whether or not anything plays (a drag's notes).
    private func startVoice(_ sourceId: String, _ pitch: Int, _ velocity: Int, _ track: Int, _ endTick: Double, _ frame: Int, hold: Int = .max) {
        guard let region = regionByPitch[pitch] else { return }

        // A key struck again is damped first, as on a piano.
        release(at: frame) { $0.sourceId == sourceId && $0.pitch == pitch }

        if voices.count >= Self.maxVoices {
            stealVoice()
        }

        let loudness = Float(velocity) / 127
        voices.append(Voice(
            sourceId: sourceId, pitch: pitch, track: track, data: region.data, read: 0, step: stepByPitch[pitch],
            gain: 0.08 + 0.92 * loudness * loudness, level: 1, startAt: frame, releaseAt: hold == .max ? .max : frame + hold, released: false,
            endTick: endTick, order: voiceOrder
        ))
        voiceOrder += 1
    }

    /// Frees a voice for a new note: the oldest released one, else the oldest.
    private func stealVoice() {
        var victim = 0
        for i in 1..<voices.count {
            let a = voices[i]
            let b = voices[victim]
            if a.released != b.released ? a.released : a.order < b.order {
                victim = i
            }
        }
        voices.remove(at: victim)
    }

    private func release(at frame: Int, where predicate: (Voice) -> Bool) {
        for i in voices.indices where predicate(voices[i]) && voices[i].releaseAt > frame {
            voices[i].releaseAt = max(frame, voices[i].startAt)
            voices[i].released = true
        }
    }

    private func startClick(_ frame: Int, accent: Bool) {
        clicks.append(Click(startAt: frame, age: 0, frequency: accent ? 1760 : 1320, gain: accent ? 0.5 : 0.3))
    }

    private func renderVoices(_ out: UnsafeMutablePointer<Float>, _ frames: Int) {
        let release = releaseFactor
        var kept = 0
        for v in voices.indices {
            var voice = voices[v]
            let last = voice.data.count - 1
            var read = voice.read
            var level = voice.level
            var alive = true
            voice.data.withUnsafeBufferPointer { data in
                var i = voice.startAt
                while i < frames {
                    if i >= voice.releaseAt {
                        level *= release
                        if level < Self.silence {
                            alive = false
                            break
                        }
                    }
                    let index = Int(read)
                    if index >= last {
                        alive = false
                        break
                    }
                    let fraction = Float(read - Double(index))
                    let sample = data[index] + (data[index + 1] - data[index]) * fraction
                    let attack: Float = read < Self.attackFrames ? Float(read / Self.attackFrames) : 1
                    out[i] += sample * voice.gain * level * attack
                    read += voice.step
                    i += 1
                }
            }

            if alive {
                voice.read = read
                voice.level = level
                voice.startAt = max(0, voice.startAt - frames)
                voice.releaseAt = voice.releaseAt == .max ? .max : max(0, voice.releaseAt - frames)
                voices[kept] = voice
                kept += 1
            }
        }
        voices.removeSubrange(kept...)
    }

    private func renderClicks(_ out: UnsafeMutablePointer<Float>, _ frames: Int) {
        let length = Int((Self.clickSeconds * sampleRate).rounded())
        let decay = 1 / (0.012 * sampleRate)
        var kept = 0
        for c in clicks.indices {
            var click = clicks[c]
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
                clicks[kept] = click
                kept += 1
            }
        }
        clicks.removeSubrange(kept...)
    }

    // MARK: - Reports

    /// Reports the transport now: inside a block, at the frame it has reached; between blocks, with frame -1.
    private func requestReport() {
        report(frame: blockFrame.map { $0 + blockOffset } ?? -1)
    }

    private func report(frame: Int) {
        let playing = transportState == .playing && timeline != nil
        let perSecond = playing ? ticksPerFrame(tempoIndex(position)) * sampleRate : 0
        reports.append(.position(PositionReport(
            tick: position, state: transportState, frame: frame, ticksPerSecond: perSecond,
            loopStart: loopStart, loopEnd: loopEnd, pass: pass
        )))
    }

    // MARK: - Storage

    private struct Timeline {
        var tempoTicks: [Double]
        var tempoUspq: [Double]
        var beatTicks: [Double]
        var beatDown: [Bool]
        var end: Double
    }

    private struct Source {
        var notes: [PlaybackNote]
        var cursor: Int
        var onsets: [Double] { notes.map { $0.onset } }
    }

    private struct Voice {
        var sourceId: String
        var pitch: Int
        var track: Int
        var data: [Float]
        var read: Double
        var step: Double
        var gain: Float
        var level: Float
        /// Frame in the current block where the voice starts (0 once it has started; past the block's end, a later block).
        var startAt: Int
        /// Frame in the current block where the release starts, or Int.max.
        var releaseAt: Int
        var released: Bool
        var endTick: Double
        var order: Int
    }

    private struct Click {
        var startAt: Int
        var age: Int
        var frequency: Double
        var gain: Double
    }
}

/// Scrubbing (#495 UX-09, the architect's design playback-model-v0.5.2, slice I4; #582 items 12 and 13): the notes a dragged
/// playhead passes, by the rule of the case file tests/ipad/MotiffLabTests/Golden/scrub.json (`scrubStrikes`).
extension PlaybackEngine {
    /// The drag's voices, apart from the piece's, so its end, Play or a seek fades them all.
    static let scrubSource = "scrub"
    /// One move strikes at most this many starts, those nearest where it went: a fast drag never floods the voices.
    static let scrubGroups = 6
    /// A note a drag strikes sounds as long as it lasts at the tempo, never longer than this, in seconds, then fades.
    static let scrubSeconds = 1.5
    /// The starts one move passes sound one after another over the time the move took, at most this long, in seconds, so
    /// a view that sends its moves seldom (a busy page, a slow frame) is heard note by note, not as a chord.
    static let scrubSpreadSeconds = 0.04
    /// How long a drag's first move is taken to last, in seconds, as nobody measured it: a frame of a fast screen.
    static let scrubFirstSeconds = 1.0 / 120

    /// A start a move of a held playhead strikes: its tick, and how far through the move the playhead reaches it, 0 to 1.
    struct ScrubStrike: Equatable {
        var onset: Double
        var at: Double
    }

    /// The one rule of what sounds while a held playhead moves (#582 items 12 and 13), for the score and the roll alike:
    /// the notes are found by their starts, not by beats. Forward the starts in (from, to] sound, back those in [to, from);
    /// on a gesture's first move (`opening`) the place it leaves counts too, so the note under the playhead sounds as it
    /// moves off it. A tie is one note in music-core's events (the importers merge a chain into its first written note),
    /// so it sounds once, from its first note, and reaching a note it continues sounds nothing. A move past more than
    /// `groups` starts strikes those nearest `to`. Each start once, in the order the playhead reaches it, with how far
    /// through the move that is.
    static func scrubStrikes(_ onsets: [Double], from: Double, to: Double, opening: Bool, groups: Int = scrubGroups) -> [ScrubStrike] {
        let forward = to >= from
        let passed = { (onset: Double) -> Bool in
            forward
                ? (onset > from || (opening && onset == from)) && onset <= to
                : onset >= to && (onset < from || (opening && onset == from))
        }
        let found = Set(onsets.filter(passed))
        let span = abs(to - from)
        let nearest = found.sorted { abs($0 - to) != abs($1 - to) ? abs($0 - to) < abs($1 - to) : $0 < $1 }.prefix(max(0, groups))
        return nearest
            .sorted { forward ? $0 < $1 : $0 > $1 }
            .map { ScrubStrike(onset: $0, at: span == 0 ? 0 : abs($0 - from) / span) }
    }

    /// A playhead dragged while stopped (#495 UX-09, #582 items 12 and 13): the position goes to `to` without striking what
    /// sounds there (a seek would) and without fading what the drag already sounds; the starts of the active sources'
    /// audible notes it passed sound by the one rule (`scrubStrikes`), each start's notes together, as a chord, and the
    /// starts one after another over the time the move took, at most `scrubSpreadSeconds`, as the playhead passed them.
    /// Each note sounds its length at the tempo, at most `scrubSeconds`, then fades as a released note does. The
    /// metronome stays silent. Ignored while playing.
    fileprivate func scrub(from: Double, to: Double) {
        guard let timeline, transportState == .stopped else { return }
        let start = min(max(0, from), timeline.end)
        let target = min(max(0, to), timeline.end)
        // How long the move took: the fewest frames between this drag's moves (the pointer may have stood still before
        // this one), at most scrubSpreadSeconds; a first move a frame of a fast screen, as nobody measured it.
        let spread = Int((Self.scrubSpreadSeconds * sampleRate).rounded())
        let took: Int
        if let last = scrubbedAt {
            scrubGap = min(scrubGap, rendered - last)
            took = min(scrubGap, spread)
        } else {
            scrubGap = .max
            took = min(Int((Self.scrubFirstSeconds * sampleRate).rounded()), spread)
        }
        let opening = scrubbedAt == nil
        scrubbedAt = rendered
        // What the last move passed and has not sounded yet sounds now, before what this one passes.
        for i in voices.indices where voices[i].sourceId == Self.scrubSource && voices[i].startAt > 0 {
            if voices[i].releaseAt != .max { voices[i].releaseAt -= voices[i].startAt }
            voices[i].startAt = 0
        }
        position = target
        relocate(chase: false)
        requestReport()
        let low = min(start, target)
        let high = max(start, target)
        var chords: [Double: [PlaybackNote]] = [:]
        for id in active {
            for note in sources[id]?.notes ?? [] where note.onset >= low && note.onset <= high && isAudible(note.track) {
                chords[note.onset, default: []].append(note)
            }
        }
        let longest = Int(Self.scrubSeconds * sampleRate)
        for strike in Self.scrubStrikes(Array(chords.keys), from: start, to: target, opening: opening) {
            let frame = Int((strike.at * Double(took)).rounded())
            for note in chords[strike.onset] ?? [] {
                let frames = Int((note.duration / ticksPerFrame(tempoIndex(note.onset))).rounded())
                startVoice(Self.scrubSource, note.pitch, note.velocity, note.track, .infinity, frame, hold: min(longest, max(1, frames)))
            }
        }
    }
}

/// Index of the last value at or before x in an ascending array, or -1.
func lastAtOrBefore(_ values: [Double], _ x: Double) -> Int {
    var lo = 0
    var hi = values.count - 1
    var found = -1
    while lo <= hi {
        let mid = (lo + hi) / 2
        if values[mid] <= x {
            found = mid
            lo = mid + 1
        } else {
            hi = mid - 1
        }
    }
    return found
}

/// Index of the first value at or after x in an ascending array, or the count.
func firstAtOrAfter(_ values: [Double], _ x: Double) -> Int {
    var lo = 0
    var hi = values.count
    while lo < hi {
        let mid = (lo + hi) / 2
        if values[mid] < x {
            lo = mid + 1
        } else {
            hi = mid
        }
    }
    return lo
}
