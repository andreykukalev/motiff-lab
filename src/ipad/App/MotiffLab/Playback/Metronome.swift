import AVFoundation
import Foundation
import QuartzCore

/// The metronome's rules, kept apart from the sound for the tests (#521 section 15).
enum MetronomeTempo {
    static let range = 30...240
    /// The beats to a bar music-core clicks (`metronome.clicks`).
    static let beatRange = 1...12
    /// The counts offered for a piece without notes (kit rules, «PDF: все состояния», «Метроном»).
    static let counts = [2, 3, 4, 6]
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
        return (own, beatRange.contains(beats) ? beats : 4, pattern)
    }

    static func keptText(own: Int?, beats: Int, pattern: ClickPattern = ClickPattern()) -> String {
        "\(own.map { String($0) } ?? "-"),\(beats)" + (pattern == ClickPattern() ? "" : ",\(pattern.kept)")
    }
}

/// The metronome (0023, #521 section 15; brief 4.4.8, canvas B-44): one for the score and the PDF view, which goes on
/// clicking as PDF | Notes hands the piece to its other view. Its switch starts and stops it at once, with or without
/// Play; it clicks the meter's beats at the tempo the notes sound at, the piece's times the speed, until the player gives
/// it a tempo of its own (brief 4.4.8). While the score plays, its own clicks go silent, the playback engine clicks with
/// the notes and its tempo is the notes' (#1334); once playback stops it clicks its own tempo again, from a bar's start. What clicks is the
/// musician's click pattern (`pattern`: every beat until they change it), and where a pattern clicks is music-core's
/// one rule for both: a bar of it for the metronome's own clock (`readBar`), its places over the piece's bars for the
/// engine (`readClicks`, `Player.clicks`); both sound them with one click (`ClickSound`), on the audio clock. Its own
/// tempo is from 30 to 240 beats a minute; the bar's beats are the piece's first bar's. It needs no notes and runs on the
/// device, so it is free. Its tempo, beats and pattern are kept per piece on the device.
@MainActor
final class Metronome: ObservableObject {
    static let shared = Metronome()
    static let minBpm = MetronomeTempo.range.lowerBound
    static let maxBpm = MetronomeTempo.range.upperBound
    /// A beat a minute for a press of − or + (B-44), so the notes' tempo, which the metronome then follows again, is
    /// always a step away.
    static let step = 1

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
    /// The note its beats are, as a metronome mark writes it: the one the piece's meter counts, «♪» in 3/8.
    @Published private(set) var note = CountedNote.quarter
    /// The tempo the player gave the metronome for this piece, or nil while it follows the notes.
    @Published private(set) var own: Int?
    /// The share of the piece's tempo the notes sound at, which a metronome following them counts at.
    @Published private(set) var pace = TempoShare.whole
    /// The piece tempo in beats a minute, exact.
    private var pieceBpm = Double(MetronomeTempo.pieceDefault)
    /// The notes' tempo as they sound, «С музыкой»: what it clicks while it follows them.
    var followed: Int { max(1, Int((pieceBpm * pace).rounded())) }

    /// The tempo it clicks at by itself, whatever plays now: the player's own for the piece, else the one the notes sound at.
    var byItself: Int { own ?? followed }

    /// Its clicks: a take's count goes before them on the same clock (TakeRun).
    let clock = ClickClock()
    /// When it clicks and whether its beats are heard, seen or both.
    let choices: MetronomeChoices
    /// Its beats at the top of the screen.
    let dots = MetronomeDots()
    /// The clicks' engine, and what starts it again after an interruption or a route change while it clicks, and stops the
    /// metronome when a call takes the audio, the app goes to the background or the screen locks, or the headphones go
    /// (EngineKeeper; v1.5 a-2, answer 29).
    private var sound: (engine: AVAudioEngine, keeper: EngineKeeper)?
    /// The pattern's places over the attached player's bars, as music-core answered them; nil until it has.
    private var track: ClickTrack?
    private var id: String?
    private let store: UserDefaults
    /// The score's player, whose engine clicks the beats heard while it plays.
    private weak var playback: Player?
    /// Whether the score plays now: the metronome's own clicks are silent then, and its tempo is the notes'.
    @Published private(set) var locked = false

    init(store: UserDefaults = .standard) {
        self.store = store
        choices = MetronomeChoices(store: store)
        clock.hear(choices.sense != .seen)
        choices.changed = { [weak self] in self?.chosen() }
    }

    /// Whether a start by Play is counted first.
    var counts: Bool { running && choices.when.counts }

    /// Another choice of when or how it clicks, heard and seen at once.
    private func chosen() {
        clock.hear(choices.sense != .seen)
        tellPlayer()
        followDots()
    }

    /// The pattern's places to the notes' player while the metronome runs, none while it does not; until music-core has answered
    /// them, only when and how it clicks, for the count and the dots.
    private func tellPlayer() {
        playback?.clicks = running ? choices.marked(track ?? ClickTrack(at: [], levels: [], starts: [])) : nil
    }

    /// The dots follow the notes while they play, the metronome's own clicks otherwise.
    private func followDots() {
        guard running, choices.sense != .heard else { return dots.follow(.nothing, beats: beats) }
        dots.follow(locked ? .notes : .clock { [weak self] in
            guard let self, let sound else { return nil }
            return clock.beat(at: CACurrentMediaTime() - sound.engine.outputNode.presentationLatency)
        }, beats: beats)
    }

    private func key(_ id: String) -> String { "motiff.pdf.metronome.\(id)" }

    /// The piece's metronome as kept on the device under `motiff.pdf.metronome.<id>`, at the piece tempo `tempo` in beats a
    /// minute of `note` and the piece's first bar's beats. A view that has neither (the PDF view) keeps those given last for
    /// the same piece; a piece never given one is at the default of 80. A piece with no id yet keeps nothing.
    func load(piece id: String?, tempo: Double? = nil, note: CountedNote? = nil, beats barBeats: Int? = nil) {
        if id == nil || id != self.id {
            pieceBpm = Double(MetronomeTempo.pieceDefault)
            self.note = .quarter
            beats = 4
            // With no notes to follow (a PDF) the speed of the piece before is nobody's.
            if playback == nil { pace = TempoShare.whole }
        }
        self.id = id
        if let tempo { pieceBpm = tempo }
        if let note { self.note = note }
        let kept = id.flatMap { MetronomeTempo.kept(store.string(forKey: key($0))) }
        own = kept?.own
        pattern = kept?.pattern ?? ClickPattern()
        if let barBeats, MetronomeTempo.beatRange.contains(barBeats) {
            beats = barBeats
        } else if let kept {
            beats = kept.beats
        }
        apply()
        readBar()
        followDots()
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
        pace = player.tempo.share
        load(piece: player.pieceKey, tempo: reading?.beatsPerMinute, note: reading?.counted, beats: player.firstBarBeats)
        readClicks()
    }

    /// The speed changed: a metronome that follows the notes counts at it (brief 4.4.8).
    func paceChanged(_ player: Player) {
        guard playback === player else { return }
        pace(player.tempo.share)
    }

    func pace(_ share: Double) {
        pace = share
        apply()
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
            let engine = try sound?.engine ?? clock.makeEngine()
            if sound == nil {
                sound = (engine, EngineKeeper(engine, wanted: { [weak self] in self?.running == true }) { [weak self] in self?.stop() })
            }
            running = true
            // A metronome started before any piece asks for its bar now.
            if clock.barless { readBar() }
            restartBars()
            if !engine.isRunning { try engine.start() }
            tellPlayer()
            followDots()
        } catch {
            stop()
        }
    }

    func stop() {
        clock.stop()
        sound?.engine.pause()
        running = false
        tellPlayer()
        followDots()
    }

    /// A tempo of the metronome's own («Без музыки»), heard from the next beat, once the notes stop where they play, and kept
    /// for the piece; the one the notes sound at is the metronome following them again.
    func change(bpm: Int) {
        let bpm = MetronomeTempo.clamped(bpm)
        own = bpm == followed ? nil : bpm
        apply()
        keep()
    }

    /// «Темп пьесы»: the metronome alone clicks at the notes' tempo again.
    func followNotes() {
        own = nil
        apply()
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

    /// Another count of beats to a bar, for a piece whose metre the app does not know (a PDF), heard from a bar's start and
    /// kept for the piece.
    func change(beats: Int) {
        guard beats != self.beats, MetronomeTempo.beatRange.contains(beats) else { return }
        self.beats = beats
        readBar()
        followDots()
        keep()
    }

    /// The click pattern changed in part (`change(pattern:)`).
    func edit(_ change: (inout ClickPattern) -> Void) {
        var next = pattern
        change(&next)
        self.change(pattern: next)
    }

    private func keep() {
        if let id { store.set(MetronomeTempo.keptText(own: own, beats: beats, pattern: pattern), forKey: key(id)) }
    }

    /// A bar of the pattern from music-core for the metronome's own clicks, which then start from a bar's start; a
    /// pattern or beats set while it answered read their own.
    private func readBar() {
        let asked = (pattern: pattern, beats: beats)
        Task {
            let answer = await PieceCore.clickBar(facadeRequest(asked.pattern.fields(beats: asked.beats)))
            guard asked.pattern == pattern, asked.beats == beats, let answer else { return }
            clock.take(ClickBar(answer))
        }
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
            tellPlayer()
        }
    }

    func slower() { change(bpm: byItself - Self.step) }
    func faster() { change(bpm: byItself + Self.step) }

    /// The tempo heard: while the score plays the one the notes sound at.
    private func apply() {
        bpm = locked ? followed : byItself
        clock.change(bpm: Double(bpm))
    }

    /// Silent while the score plays; when it stops, the clicks start again from the first beat of a bar.
    func lock(_ playing: Bool) {
        guard playing != locked else { return }
        locked = playing
        apply()
        restartBars()
        followDots()
    }

    /// Its bars from their first beat, unless the score plays: a take's count before them ends.
    func restartBars() {
        clock.restart(bpm: Double(bpm), running: running && !locked)
    }
}
