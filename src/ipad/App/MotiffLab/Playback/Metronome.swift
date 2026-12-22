import AVFoundation
import Foundation

/// What the render thread and the screen share: the tempo, the bar as the click pattern has it, and the place
/// sounding now. The metronome's, and the one a take's click is heard again by (TakeClicks).
final class ClickClock: @unchecked Sendable {
    let lock = NSLock()
    /// The sound's frames a second, set as the clock's engine is made (`Metronome.clickEngine`).
    var rate = 48000.0
    var bpm = 80.0
    /// The bar's places and which bars click, as music-core answers the pattern (`ClickBar`): nothing clicks before
    /// it is answered.
    var bar = ClickBar()
    var running = false
    /// Frames into the place sounding now, and that place counted from the start.
    var phase = 0.0
    var count = 0

    var beat: Int {
        lock.lock()
        defer { lock.unlock() }
        return running && !bar.levels.isEmpty ? count % bar.levels.count / bar.parts : -1
    }

    /// The frames a place of the bar lasts. Read under the lock.
    var framesPerPlace: Double { rate * 60 / max(1, bpm) / Double(bar.parts) }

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
        let frames = max(0, seconds) * rate
        count = Int(frames / framesPerPlace)
        phase = frames - Double(count) * framesPerPlace
        running = true
    }

    func stop() {
        lock.lock()
        running = false
        lock.unlock()
    }
}

/// The metronome's rules, kept apart from the sound for the tests (#521 section 15, the web app's `metronome.ts`).
enum MetronomeTempo {
    static let range = 30...240
    /// The beats to the bar the pill goes through.
    static let beatChoices = [2, 3, 4, 6]
    /// The piece tempo while nothing states one: music-core's `PlaybackTempo.PieceDefaultPerMinute` (version 0.5.5).
    static let pieceDefault = 80

    static func clamped(_ bpm: Int) -> Int {
        min(range.upperBound, max(range.lowerBound, bpm))
    }

    /// What is kept for a piece on the device: "bpm,beats" for a tempo the player gave the metronome, "-,beats" while it
    /// follows the piece tempo, and after them the click pattern once the musician changed it (`ClickPattern.kept`; a
    /// value kept before the pattern reads as every beat clicking); nil for anything else.
    static func kept(_ value: String?) -> (own: Int?, beats: Int, pattern: ClickPattern)? {
        guard let parts = value?.split(separator: ",", omittingEmptySubsequences: false), parts.count >= 2,
              let beats = Int(parts[1]) else { return nil }
        let own = Int(parts[0]).map(clamped)
        guard own != nil || parts[0] == "-" else { return nil }
        guard let pattern = parts.count == 2 ? ClickPattern() : ClickPattern.kept(Array(parts.dropFirst(2))) else { return nil }
        return (own, beatChoices.contains(beats) ? beats : 4, pattern)
    }

    static func keptText(own: Int?, beats: Int, pattern: ClickPattern = ClickPattern()) -> String {
        "\(own.map { String($0) } ?? "-"),\(beats)" + (pattern == ClickPattern() ? "" : ",\(pattern.kept)")
    }
}

/// The metronome (0023, #521 section 15; brief 4.4.8, canvas B-44): one for the score and the PDF view, which goes on
/// clicking as PDF | Notes hands the piece to its other view. Its switch starts and stops it at once, with or without
/// Play; it clicks the piece tempo (never times the playback pace) until the player gives it a tempo of its own. While
/// the score plays, its own clicks go silent and the playback engine clicks with the notes, so the two never drift
/// apart at another pace; once playback stops it clicks its own tempo again, from a bar's start. What clicks is the
/// musician's click pattern (`pattern`: every beat until they change it), and where a pattern clicks is music-core's
/// one rule for both: a bar of it for the metronome's own clock (`readBar`), its places over the piece's bars for the
/// engine (`readClicks`, `Player.clicks`); both sound them with one click (`ClickSound`), on the audio clock. From 30 to
/// 240 beats a minute with 2, 3, 4 or 6 beats to the bar. It needs no notes and runs on the device, so it is free. Its
/// tempo, beats and pattern are kept per piece on the device.
@MainActor
final class Metronome: ObservableObject {
    static let shared = Metronome()
    static let minBpm = MetronomeTempo.range.lowerBound
    static let maxBpm = MetronomeTempo.range.upperBound
    /// A beat a minute for a press of − or + (B-44), so the piece tempo, which the metronome then follows again, is
    /// always a step away.
    static let step = 1
    /// The beats to the bar the button goes through.
    static let beatChoices = MetronomeTempo.beatChoices

    @Published private(set) var running = false
    @Published private(set) var bpm = MetronomeTempo.pieceDefault
    @Published private(set) var beats = 4
    /// The beat sounding now, from 0, or -1 when stopped: read from the audio clock when asked, never published (the
    /// screen draws no beat, and nothing is drawn again with every click).
    var beat: Int { clock.beat }
    /// What clicks now and how far into its bars the clock is, in seconds, for a take recorded with it (PolkaTakes,
    /// `TakeClick`); nil while the metronome does not click by itself.
    var clicking: (bpm: Int, beats: Int, pattern: ClickPattern, seconds: Double)? {
        running && !locked ? (bpm, beats, pattern, clock.seconds) : nil
    }
    /// What of the bar clicks and the bars of silence, as the musician set them for this piece.
    @Published private(set) var pattern = ClickPattern()
    /// The beat's note as the piece's tempo mark writes it: "♩", or "♩." for a dotted quarter.
    @Published private(set) var note = "♩"
    /// The tempo the player gave the metronome for this piece, or nil while it follows the piece tempo.
    @Published private(set) var own: Int?
    /// The piece tempo in beats a minute, as the score's mark shows it.
    private(set) var pieceBpm = MetronomeTempo.pieceDefault

    private let clock = ClickClock()
    private var engine: AVAudioEngine?
    /// Starts the clicks' engine again after an interruption or a route change while it clicks, and stops the metronome
    /// when a call takes the audio, the app goes to the background or the screen locks, or the headphones go (EngineKeeper;
    /// v1.5 a-2, answer 29).
    private var keeper: EngineKeeper?
    /// Whether the pattern's bar was asked of music-core (`readBar`): a metronome started before any piece asks then.
    private var barAsked = false
    /// The pattern's places over the attached player's bars, as music-core answered them; nil until it has.
    private var track: ClickTrack?
    private var taps: [Double] = []
    private var id: String?
    private let store: UserDefaults
    /// The score's player, whose engine clicks the beats heard while it plays.
    private weak var playback: Player?
    /// Whether the score plays now: the metronome's own clicks are silent then.
    private var locked = false

    init(store: UserDefaults = .standard) {
        self.store = store
    }

    private func key(_ id: String) -> String { "motiff.pdf.metronome.\(id)" }

    /// The piece's metronome as kept on the device under `motiff.pdf.metronome.<id>`, at the piece tempo `tempo` in beats a
    /// minute and the piece's first bar's beats. A view that has neither (the PDF view) keeps those given last for the same
    /// piece; a piece never given one is at the default of 80. A piece with no id yet keeps nothing.
    func load(piece id: String?, tempo: Int? = nil, note: String? = nil, beats barBeats: Int? = nil) {
        if id == nil || id != self.id {
            pieceBpm = MetronomeTempo.pieceDefault
            self.note = "♩"
            beats = 4
        }
        self.id = id
        if let tempo { pieceBpm = MetronomeTempo.clamped(tempo) }
        if let note { self.note = note }
        let kept = id.flatMap { MetronomeTempo.kept(store.string(forKey: key($0))) }
        own = kept?.own
        pattern = kept?.pattern ?? ClickPattern()
        if let kept {
            beats = kept.beats
        } else if let barBeats, MetronomeTempo.beatChoices.contains(barBeats) {
            beats = barBeats
        }
        apply()
        readBar()
    }

    /// The score's player: its engine clicks while the metronome runs, and the metronome follows its piece tempo and keeps
    /// silent while it plays.
    func attach(_ player: Player) {
        playback = player
        track = nil
        pieceChanged(player)
        playbackChanged(player)
    }

    /// The score closed: the metronome clicks on its own again.
    func detach(_ player: Player) {
        guard playback === player else { return }
        player.clicks = nil
        playback = nil
        track = nil
        lock(false)
    }

    /// The player's piece tempo, read again (the player set it, or the notes changed).
    func pieceChanged(_ player: Player) {
        guard playback === player else { return }
        let reading = player.tempo.reading
        // The time signature's numerator counts eighths in 6/8, where the metronome clicks dotted quarters.
        let bar = player.firstBarBeats.map { reading?.dotted == true && $0 % 3 == 0 ? $0 / 3 : $0 }
        load(piece: player.pieceKey, tempo: reading?.startBeats, note: reading?.note, beats: bar)
        readClicks()
    }

    /// Playback started or stopped.
    func playbackChanged(_ player: Player) {
        guard playback === player else { return }
        lock(player.state == .playing)
    }

    /// The system paused the player's piece (an interruption, the app in the background or the screen locked, the
    /// headphones gone; v1.4 a-1): a metronome that clicked with the piece stops with it rather than click on by itself
    /// (from the speaker once the headphones went); one the player paused goes on as before. Called before the transport
    /// shows the pause, while it is still locked to the piece: its own keeper stops it too (v1.5), but the two hear the
    /// system in no set order, and unlocked first it would click once. That click is the render thread's and no test can
    /// see it (`PlayerInterruptionTests` shows only that the metronome ends stopped, as either keeper would leave it).
    func stopWithSystemPause(of player: Player) {
        guard playback === player, locked, running else { return }
        stop()
    }

    func toggle() {
        running ? stop() : start()
    }

    func start() {
        guard !running else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            let engine = try self.engine ?? Self.clickEngine(clock)
            if self.engine == nil {
                keeper = EngineKeeper(engine, wanted: { [weak self] in self?.running == true }) { [weak self] in self?.stop() }
            }
            self.engine = engine
            running = true
            if !barAsked { readBar() }
            restartClock()
            if !engine.isRunning { try engine.start() }
            playback?.clicks = track
        } catch {
            stop()
        }
    }

    func stop() {
        clock.stop()
        engine?.pause()
        running = false
        playback?.clicks = nil
    }

    /// A new tempo or beats to the bar, heard from the next beat and kept for the piece; the piece tempo itself is the
    /// metronome following the piece again.
    func change(bpm: Int, beats: Int) {
        let bpm = MetronomeTempo.clamped(bpm)
        own = bpm == pieceBpm ? nil : bpm
        let before = self.beats
        self.beats = Self.beatChoices.contains(beats) ? beats : 4
        apply()
        if self.beats != before { readBar() }
        keep()
    }

    /// A new click pattern, heard from a bar's start and kept for the piece.
    func change(pattern: ClickPattern) {
        guard pattern != self.pattern else { return }
        self.pattern = pattern
        readBar()
        readClicks()
        keep()
    }

    private func keep() {
        if let id { store.set(MetronomeTempo.keptText(own: own, beats: beats, pattern: pattern), forKey: key(id)) }
    }

    /// A bar of the pattern from music-core for the metronome's own clicks, which then start from a bar's start; a
    /// pattern or beats set while it answered read their own.
    private func readBar() {
        barAsked = true
        let asked = (pattern: pattern, beats: beats)
        Task {
            let answer = await PieceCore.clickBar(facadeRequest(asked.pattern.fields(beats: asked.beats)))
            guard asked.pattern == pattern, asked.beats == beats, let answer else { return }
            take(ClickBar(answer))
        }
    }

    private func take(_ bar: ClickBar) {
        clock.lock.lock()
        clock.bar = bar
        clock.phase = 0
        clock.count = 0
        clock.lock.unlock()
    }

    /// The pattern's places over the attached player's bars from music-core, for the engine's clicks with the notes; a
    /// pattern set, or another player attached, while it answered reads its own.
    private func readClicks() {
        guard let player = playback, let piece = player.piece else { return }
        let asked = pattern
        Task {
            let answer = await PieceCore(piece: piece).clicks(facadeRequest(asked.fields()))
            guard asked == pattern, playback === player, let clicks = answer.value else { return }
            track = ClickTrack(clicks)
            if running { player.clicks = track }
        }
    }

    func slower() { change(bpm: bpm - Self.step, beats: beats) }
    func faster() { change(bpm: bpm + Self.step, beats: beats) }

    func nextBeats() {
        let index = Self.beatChoices.firstIndex(of: beats) ?? 2
        change(bpm: bpm, beats: Self.beatChoices[(index + 1) % Self.beatChoices.count])
    }

    /// A tap on the tempo: the tempo of the last few taps, once there are two.
    func tap(at now: Double = Date().timeIntervalSince1970 * 1000) {
        taps = taps.filter { now - $0 <= 8000 } + [now]
        if let tapped = Self.tappedBpm(taps) { change(bpm: tapped, beats: beats) }
    }

    /// The mean gap of up to the last four taps (milliseconds), in beats a minute; nil with fewer than two taps or when the
    /// last gap is over two seconds (a new start). As the web app's `tappedBpm`.
    nonisolated static func tappedBpm(_ times: [Double]) -> Int? {
        guard times.count >= 2, times[times.count - 1] - times[times.count - 2] <= 2000 else { return nil }
        let recent = Array(times.suffix(5))
        let gaps = zip(recent.dropFirst(), recent).map { $0 - $1 }.filter { $0 > 0 && $0 <= 2000 }
        guard !gaps.isEmpty else { return nil }
        return MetronomeTempo.clamped(Int((60000 / (gaps.reduce(0, +) / Double(gaps.count))).rounded()))
    }

    /// The tempo heard: the player's own for the piece, else the piece tempo; the beats to the bar with it.
    private func apply() {
        bpm = own ?? pieceBpm
        clock.lock.lock()
        clock.bpm = Double(bpm)
        clock.lock.unlock()
    }

    /// Silent while the score plays; when it stops, the clicks start again from the first beat of a bar.
    private func lock(_ playing: Bool) {
        guard playing != locked else { return }
        locked = playing
        restartClock()
    }

    private func restartClock() {
        clock.lock.lock()
        clock.bpm = Double(bpm)
        clock.phase = 0
        clock.count = 0
        clock.running = running && !locked
        clock.lock.unlock()
    }

}

extension Metronome {
    /// An engine that sounds the clicks of `clock`, which is told the engine's frames a second: the metronome's own,
    /// and the one a take's click is heard again by (TakeClicks).
    static func clickEngine(_ clock: ClickClock) throws -> AVAudioEngine {
        let engine = AVAudioEngine()
        let rate = engine.outputNode.outputFormat(forBus: 0).sampleRate > 0 ? engine.outputNode.outputFormat(forBus: 0).sampleRate : 48000
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else {
            throw NSError(domain: "Metronome", code: 1)
        }
        clock.lock.lock()
        clock.rate = rate
        clock.lock.unlock()
        let node = clickNode(format: format, clock: clock, rate: rate)
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        return engine
    }

    /// The node that renders the clicks. It is made outside the main actor: its block runs on the audio thread.
    nonisolated fileprivate static func clickNode(format: AVAudioFormat, clock: ClickClock, rate: Double) -> AVAudioSourceNode {
        let length = ClickSound.seconds * rate
        let decay = 1 / (ClickSound.decaySeconds * rate)
        return AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let first = buffers.first, let data = first.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            clock.lock.lock()
            defer { clock.lock.unlock() }
            // The bar's places are music-core's (`ClickBar`): this only sounds each by its level, in the bars that click.
            let places = clock.bar.levels.count
            let framesPerPlace = clock.framesPerPlace
            for frame in 0..<Int(frameCount) {
                var sample: Float = 0
                if clock.running, places > 0 {
                    if clock.phase < length, ClickCycle.sounds(clock.bar.cycle, bar: clock.count / places),
                       let tone = ClickSound.tone(clock.bar.levels[clock.count % places]) {
                        sample = Float(sin(2 * Double.pi * tone.frequency / rate * clock.phase) * exp(-clock.phase * decay) * tone.gain)
                    }
                    clock.phase += 1
                    if clock.phase >= framesPerPlace {
                        clock.phase -= framesPerPlace
                        clock.count += 1
                    }
                }
                data[frame] = sample
            }
            for other in buffers.dropFirst() {
                other.mData?.copyMemory(from: data, byteCount: Int(other.mDataByteSize))
            }
            return noErr
        }
    }
}
