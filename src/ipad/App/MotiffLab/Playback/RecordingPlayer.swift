import AVFoundation
import Foundation
import QuartzCore

/// The sound of a recording picked up by ear (brief 4.13.10 and 7.20; canvas B-145 to B-147): one recording played from
/// its file by an `AVAudioPlayerNode` through an `AVAudioUnitTimePitch`, which slows it without a change of pitch and
/// shifts it by semitones and cents (the stage 2 brief's decision 1: the unit stays inside this type, so that a bundled
/// library can take its place). Play, a touch and the dragged cursor follow the app's one playback model (`PlaybackModel`,
/// its tick here a millisecond), with no selection given to it: what plays from the cursor, the segment or the recording
/// past it, and what comes at its end is the recording's own rule (kit rules, «Цикл»; `passage`). The segment's rules are
/// `RecordingSegment`, and what the node has played is read through `RecordingRun`. No view, no words and nothing saved belong here.
@MainActor
final class RecordingPlayer: ObservableObject {
    /// Why the recording does not sound, for the interface to word.
    enum Failure: Equatable, Sendable {
        /// The file has no sound this iPad reads: gone, damaged, protected, or of more than two channels.
        case unreadable
        /// The iPad's audio did not start.
        case noSound
    }

    @Published private(set) var state = TransportState.stopped
    /// The recording is loaded and the audio runs: Play answers at once.
    @Published private(set) var ready = false
    @Published private(set) var failure: Failure?
    /// How long the recording is, in whole milliseconds; 0 before it is loaded.
    @Published private(set) var length = 0
    /// Why the sound stopped when the musician did not stop it, for the interface to word; nil again with the
    /// musician's next act on the sound (Play, a touch of the wave, «Цикл», a segment set).
    @Published private(set) var halt: Halt?

    enum Halt: Equatable, Sendable {
        /// A call, another app's sound, the background or the headphones gone paused it where it was (brief 6.6).
        case interrupted
        /// What played, the segment or the recording, was heard to its end with «Цикл» off (E-recloop-10).
        case ended
    }

    /// The speed, 25 % to 150 % of the recording's own with the pitch kept (brief 4.13.10). A change is heard at once, the lap going on
    /// from where it is (E-recloop-8).
    let tempo = RecordingSpeed()

    static let semitoneRange = -12...12
    static let centRange = -50...50
    /// The pause between laps, in milliseconds (B-147: none to 3 s).
    static let lapPauseRange = 0...3000

    /// The shift of the pitch in semitones and, for a recording between the piano's keys, in cents (Andrei's answer 2 of
    /// 16 December), heard at once; a value out of range is kept as the nearest in it, as `RecordingSpeed.percent`.
    @Published var semitones = 0 {
        didSet {
            let kept = Self.nearest(semitones, in: Self.semitoneRange)
            if kept != semitones { semitones = kept }
            tunePitch()
        }
    }

    @Published var cents = 0 {
        didSet {
            let kept = Self.nearest(cents, in: Self.centRange)
            if kept != cents { cents = kept }
            tunePitch()
        }
    }

    /// The pause between laps of the segment, in the listener's own time whatever the speed; at 0 the laps follow each
    /// other with no gap. E-recloop-9: changed between none and some while a lap sounds, the lap goes on from where it
    /// is, scheduled anew.
    @Published var lapPause = 0 {
        didSet {
            let kept = Self.nearest(lapPause, in: Self.lapPauseRange)
            if kept != lapPause { lapPause = kept }
            if let running = run, running.plan.rounds, (running.plan.lap == nil) == (lapPause == 0) { restart() }
        }
    }

    private static func nearest(_ value: Int, in range: ClosedRange<Int>) -> Int {
        min(range.upperBound, max(range.lowerBound, value))
    }

    // MARK: - The segment and «Цикл»

    /// The segment the musician set, nil with none. It changes only through `markStart`, `markEnd`, `nudge`, `draw` and
    /// `hold(segment:)`.
    @Published private(set) var segment: RecordingSegment?
    /// «Цикл»: what plays goes round, the segment or the whole recording; off, it plays once and the cursor goes back to
    /// its start. It never starts the sound, and no segment set turns it on.
    @Published private(set) var cycle = true

    /// Where the sound is heard now, in whole milliseconds: read when it is needed (a frame of the wave's cursor,
    /// «Отсюда»), never published at the frame rate. In the pause between laps it is the segment's start.
    var heard: Int {
        RecordingRun.milliseconds(at: heardPlace().frame, rate: sampleRate)
    }

    /// The times the sound went round the segment since the recording was loaded: a count, as `PositionReport.laps`.
    var laps: Int {
        lapsBefore + heardPlace().laps
    }

    /// One event of the playback model, as `Player.apply`: Play and pause (`.press`), a touch of the wave or a mark, which
    /// brings the sound to its point (`.place`), a cursor dragged (`.grab`, `.drag`, `.release`). Nothing before the
    /// recording is loaded (`ready`).
    func apply(_ event: PlaybackModel.Event) {
        guard ready else { return }
        let now = PlaybackModel.State(selection: nil, loop: false, tick: Double(heard), transport: state)
        perform(PlaybackModel.next(now, event).steps)
    }

    /// «Цикл» on or off. While the sound goes on, it is heard at the end of what plays: what is heard now plays to its end
    /// and then goes round, or stops back at its start. In the pause between laps that end has come: off, it stops there.
    func turnCycle(_ on: Bool) {
        guard cycle != on else { return }
        cycle = on
        if halt != nil { halt = nil }
        if resting != nil {
            settle()
            show(.stopped)
        } else {
            restart()
        }
    }

    /// A segment starts where the sound is, its end open until `markEnd`.
    func markStart() {
        put(.from(heard, length: length))
    }

    /// The segment ends where the sound is, and the sound goes to its start (E-recloop-5: paused, it stays paused).
    func markEnd() {
        put(.until(heard, after: segment, length: length), atStart: true)
    }

    /// An edge a step earlier or later.
    func nudge(_ edge: RecordingSegment.Edge, later: Bool) {
        guard let segment else { return }
        put(segment.moved(edge, by: later ? RecordingSegment.step : -RecordingSegment.step, length: length))
    }

    /// A segment drawn by a finger over the wave, between two moments in any order.
    func draw(_ one: Int, _ other: Int) {
        put(.between(one, other, length: length))
    }

    /// A segment as it was kept (a bookmark opened), held within the recording, or none: the segment is cleared. Nothing
    /// before the recording is loaded (`ready`), as every change of the segment.
    func hold(segment new: RecordingSegment?) {
        put(new?.within(length))
    }

    /// While an edge of the segment is dragged (kit rules, 18.12; R-03): `stretch`, the second at the edge, goes round
    /// at the speed set, apart from the place and the segment, while the sound stands; nil ends it. A stretch within a
    /// tenth of the one going round leaves it be (`RecordingScrub.near`).
    func audition(_ stretch: Range<Int>?) {
        guard let stretch else { return quiet() }
        if !RecordingScrub.near(aside, stretch) { sound(stretch, loops: true) }
    }

    /// The stretch heard once (a draft's приём «Как на записи», `ScoreController.hearTechnique`; a take): held as the segment
    /// with «Цикл» off and played from its start, back where it stops at its end. Nothing before the recording is loaded
    /// (`ready`). Changes the segment, «Цикл» and the transport.
    func playOnce(_ stretch: RecordingSegment) {
        guard ready else { return }
        turnCycle(false)
        hold(segment: stretch)
        apply(.place(Double(segment?.start ?? 0)))
        if state != .playing { apply(.press) }
    }

    /// The segment changed. The cursor stays where the new one holds it, else it goes to its start (kit rules, «Курсор
    /// звука, место и что звучит»); a sound that plays goes on from there, to the end of what plays now. Changes `segment`,
    /// the place and the run. `atStart`: to its start in any case, as at an end put where the cursor is, a frame's rounding inside it.
    private func put(_ new: RecordingSegment?, atStart: Bool = false) {
        guard ready, new != segment else { return }
        segment = new
        if halt != nil { halt = nil }
        let at = heardPlace().frame
        let from = segmentFrames.map { !atStart && $0.contains(at) ? at : $0.lowerBound } ?? at
        let next = plays(from: from)
        guard from != at || next != passage else { return }
        let playing = state == .playing
        settle()
        (place, passage) = (from, next)
        if playing { start() }
        show(run == nil ? .stopped : .playing)
    }

    /// The whole segment in the file's frames; nil with none, and while its end is open.
    private var segmentFrames: Range<Int64>? {
        guard let range = segment?.range else { return nil }
        return RecordingRun.frame(at: range.lowerBound, rate: sampleRate)..<RecordingRun.frame(at: range.upperBound, rate: sampleRate)
    }

    /// What plays from a frame (kit rules, «Цикл»): the segment, from inside it; from outside, the recording, on past the
    /// segment.
    private func plays(from place: Int64) -> Range<Int64> {
        if let segmentFrames, segmentFrames.contains(place) { return segmentFrames }
        return 0..<frames
    }

    // MARK: - The audio

    private let audio = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let unit = AVAudioUnitTimePitch()
    private var file: AVAudioFile?
    private var sampleRate = 0.0
    /// The file's length in frames.
    private var frames: Int64 = 0
    /// Where the sound waits while no run plays, in frames.
    private var place: Int64 = 0
    /// What plays from the place, in frames (`plays(from:)`), decided as the sound starts or is put somewhere: at its end
    /// it goes round or stops back at its start.
    private var passage: Range<Int64> = 0..<0
    /// What the node loops: what plays, while «Цикл» is on.
    private var loop: Range<Int64>? { cycle ? passage : nil }
    /// What the node plays now; nil while paused, stopped or in the pause between laps.
    private var run: Running?
    /// The runs started so far: a stretch's end told for an earlier run is dropped.
    private var runs = 0
    private var lapsBefore = 0
    /// What the stretch unit holds of the file, in its frames, whatever the speed: its latency (E-recloop-12).
    private var held: Int64 = 0
    /// The silence played behind a run's last stretch, `RecordingRun.flush` frames long (E-recloop-12).
    private var silence: AVAudioPCMBuffer?
    /// The pause between laps under way.
    private var resting: Task<Void, Never>?
    /// What a gesture over the wave sounds apart from the playing (`RecordingScrub`), in milliseconds; nil with none.
    private var aside: Range<Int>?
    /// Pauses the sound on a call, in the background and when the headphones go, and starts the engine again
    /// (brief 6.6, `EngineKeeper`); none once shut down.
    private var keeper: EngineKeeper?
    private var changes: NSObjectProtocol?
    private var asked = false
    private var shutDown = false

    /// Source frames kept queued behind the stretch sounding when the laps follow with no pause: three seconds, so that a
    /// lap's end told late (the latency of wireless headphones, a busy main thread) never finds the node empty.
    private static let queuedSeconds = 3.0
    /// How near its end a stretch must be heard, beyond the latency, for its end to be believed (`played`), in seconds
    /// of the file.
    private static let endSlack = 0.5
    /// The most frames of the file a second of the listener's time can hold, as a share of its rate: the fastest speed.
    private static let fastest = Double(RecordingSpeed.range.upperBound) / 100

    private struct Running {
        let plan: RecordingRun
        let number: Int
        /// The latency after the stretch unit as the run began (the mixer's and the output's), in seconds.
        let latency: Double
        /// When the run began (`CACurrentMediaTime`).
        let began = CACurrentMediaTime()
        /// The most frames of the run heard so far: the place never steps back within a run.
        var furthest: Int64 = 0
    }

    /// The file opened off the main thread, handed to the main actor once.
    private struct Opened: @unchecked Sendable {
        let file: AVAudioFile

        /// Nil when the iPad reads no sound in the file, or more channels than the unit takes.
        init?(_ url: URL) {
            guard let file = try? AVAudioFile(forReading: url), file.length > 0, file.processingFormat.sampleRate > 0,
                  (1...2).contains(file.processingFormat.channelCount) else { return nil }
            self.file = file
        }
    }

    init() {
        tempo.changed = { [weak self] percent in self?.setSpeed(percent) }
    }

    deinit {
        if let changes { NotificationCenter.default.removeObserver(changes) }
    }

    /// Opens the recording at `url` (its copy kept on this iPad) off the main thread and starts the audio, so that Play
    /// answers within its budget (docs/performance.md: sound within 100 ms). One recording for a player; a file that
    /// cannot be read, or audio that does not start, is `failure`.
    func load(_ url: URL) async {
        guard !asked else { return }
        asked = true
        let opened = await Task.detached(priority: .userInitiated) { Opened(url) }.value
        guard !shutDown else { return }
        guard let opened else {
            failure = .unreadable
            return
        }
        let format = opened.file.processingFormat
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            audio.attach(node)
            audio.attach(unit)
            audio.connect(node, to: unit, format: format)
            audio.connect(unit, to: audio.mainMixerNode, format: format)
            audio.prepare()
            try audio.start()
        } catch {
            failure = .noSound
            return
        }
        keeper = EngineKeeper(audio) { [weak self] in self?.interrupted() }
        changes = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: audio, queue: .main) { [weak self] _ in
            // A turn of the main queue later: the keeper's own observer has started the engine again by then.
            DispatchQueue.main.async { [weak self] in MainActor.assumeIsolated { self?.engineChanged() } }
        }
        file = opened.file
        sampleRate = format.sampleRate
        frames = opened.file.length
        length = RecordingRun.milliseconds(at: frames, rate: sampleRate)
        tunePitch()
        setSpeed(tempo.percent)
        ready = true
    }

    /// The unit at `percent` of the speed, and `held` and `silence` read again: its latency may change with the rate (E-recloop-12).
    private func setSpeed(_ percent: Int) {
        unit.rate = Float(percent) / 100
        guard let format = file?.processingFormat else { return }
        held = Int64((max(0, unit.latency) * sampleRate).rounded(.up))
        silence = Self.silence(lasting: RecordingRun.flush(held: held, rate: sampleRate), format: format)
    }

    /// Stops the sound and the audio engine; the screen calls this when it closes.
    func shutdown() {
        shutDown = true
        settle()
        show(.stopped)
        keeper = nil
        if let changes { NotificationCenter.default.removeObserver(changes) }
        changes = nil
        audio.stop()
        ready = false
    }

    /// A gesture's stretch of the file on the node, once or round, through the stretch unit as the playing; only while
    /// nothing else plays. Read whole first (a second at most), so a stretch that goes round needs no more scheduling.
    /// Changes `aside`.
    private func sound(_ stretch: Range<Int>, loops: Bool) {
        guard let file, run == nil, resting == nil, audio.isRunning else { return }
        let from = RecordingRun.frame(at: Double(stretch.lowerBound), rate: sampleRate)
        let count = AVAudioFrameCount(clamping: min(frames, RecordingRun.frame(at: Double(stretch.upperBound), rate: sampleRate)) - from)
        guard count > 0, let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: count) else { return quiet() }
        file.framePosition = from
        guard (try? file.read(into: buffer, frameCount: count)) != nil else { return quiet() }
        let done: AVAudioPlayerNodeCompletionHandler? = loops ? nil : Self.heard(aside: stretch, of: self)
        node.stop()
        node.scheduleBuffer(buffer, at: nil, options: loops ? .loops : [], completionCallbackType: .dataPlayedBack, completionHandler: done)
        node.play()
        aside = stretch
    }

    /// A gesture's stretch played once was heard or taken off: `aside` cleared if still that one, so a cursor dragged back
    /// into a grain heard to its end sounds it again (E-reccursor-15). Made off the main actor, as `told`.
    private nonisolated static func heard(aside stretch: Range<Int>, of owner: RecordingPlayer) -> AVAudioPlayerNodeCompletionHandler {
        { [weak owner] _ in
            guard let owner else { return }
            Task { @MainActor in if owner.aside == stretch { owner.aside = nil } }
        }
    }

    /// A gesture's sound stops. Changes `aside`.
    private func quiet() {
        guard aside != nil else { return }
        aside = nil
        node.stop()
    }

    private func tunePitch() {
        unit.pitch = Float(semitones * 100 + cents)
    }

    /// The model's steps to the node, each meaning what it means to the notes' engine (`PlaybackEngine.handle`), then one
    /// new run for them all when the sound goes on. Changes the place, what plays and the transport.
    private func perform(_ steps: [TransportStep]) {
        guard file != nil else { return }
        var playing = state == .playing
        var changed = false
        var scrubbed: Int?
        for step in steps {
            switch step {
            case .pause:
                settle()
                // At its end to the millisecond, only the stretch unit was still playing it out: over, as `end`.
                if heard >= RecordingRun.milliseconds(at: passage.upperBound, rate: sampleRate) { place = passage.lowerBound }
                playing = false
            case .play:
                if !playing, begin() {
                    playing = true
                    changed = true
                }
            case .seek(let at), .scrub(_, let at):
                // E-recloop-6: in the pause between laps the wait is over, and the sound plays from the place at once.
                settle()
                place = min(max(0, RecordingRun.frame(at: at, rate: sampleRate)), frames)
                passage = plays(from: place)
                changed = true
                if case .scrub = step { scrubbed = Int(at) }
            case .scrubEnd:
                quiet()
            case .loop, .loopOff, .once:
                // Asked only for a selection, which the model is not given (`apply`).
                break
            }
        }
        // A cursor dragged while the sound stands (the model's grab paused it) sounds what is under it (kit rules, 18.12).
        if let scrubbed, !playing {
            let grain = RecordingScrub.grain(at: scrubbed, sounding: aside, length: length)
            if grain != aside { sound(grain, loops: false) }
        }
        if playing && changed { start() }
        if halt != nil { halt = nil }
        show(run == nil ? .stopped : .playing)
    }

    /// Play from a standstill: from the place, at the file's end from its start. False, with nothing moved, while the audio
    /// cannot run: an engine the system stopped and never said may start is started again, and while it cannot (a call goes
    /// on) Play is dropped, so the sound never starts by itself later (as `Player.send`). Changes the place and what plays.
    private func begin() -> Bool {
        keeper?.restart()
        guard keeper?.running == true else { return false }
        quiet()
        if place >= frames { place = 0 }
        passage = plays(from: place)
        return true
    }

    /// A new run of the node from the place: what was scheduled goes and the first stretch plays, with the laps queued
    /// behind it, or the silence that lets the stretch unit play the last stretch out (E-recloop-12). Nothing runs when
    /// the engine is stopped. Changes `run`. With no silence made, the last stretch tells its own end (seamless laps need none).
    private func start() {
        settle()
        guard let file, audio.isRunning else { return }
        // «Цикл» turned on as the last of what played once was playing out: it goes round.
        if cycle, place >= passage.upperBound { place = passage.lowerBound }
        let plan = RecordingRun(from: place, loop: loop, length: passage.upperBound, seamless: lapPause == 0)
        guard !plan.first.isEmpty else { return end() }
        runs += 1
        Self.schedule(plan.first, of: file, on: node, then: plan.lap != nil || silence == nil ? Self.told(run: runs, to: self) : nil)
        if let lap = plan.lap {
            for _ in 0..<plan.lapsQueued(ahead: Int64(sampleRate * Self.queuedSeconds)) {
                Self.schedule(lap, of: file, on: node, then: Self.told(run: runs, to: self))
            }
        } else if let silence {
            node.scheduleBuffer(
                silence, at: nil, options: [], completionCallbackType: .dataPlayedBack, completionHandler: Self.told(run: runs, to: self)
            )
        }
        node.play()
        run = Running(plan: plan, number: runs, latency: max(0, node.outputPresentationLatency - unit.latency))
    }

    /// The run under way scheduled anew from where it is heard: «Цикл» or a pause changed while it sounds.
    private func restart() {
        guard run != nil else { return }
        start()
        show(run == nil ? .stopped : .playing)
    }

    /// A stretch of the file queued on the node, with what it does once the stretch is heard.
    private nonisolated static func schedule(
        _ stretch: Range<Int64>, of file: AVAudioFile, on node: AVAudioPlayerNode, then told: AVAudioPlayerNodeCompletionHandler?
    ) {
        node.scheduleSegment(
            file, startingFrame: stretch.lowerBound, frameCount: AVAudioFrameCount(clamping: stretch.count), at: nil,
            completionCallbackType: .dataPlayedBack, completionHandler: told
        )
    }

    /// What the node calls once a stretch, or the silence behind the last, was heard: `played` on the main thread with
    /// the run it belongs to. Made outside the main actor: the node calls back on a thread of its own.
    private nonisolated static func told(run: Int, to owner: RecordingPlayer) -> AVAudioPlayerNodeCompletionHandler {
        { [weak owner] _ in
            guard let owner else { return }
            Task { @MainActor in owner.played(run: run) }
        }
    }

    /// A lap of seamless laps, or the silence behind a run's last stretch, was heard to its end: then the stretch's
    /// last frame was heard, the stretch unit let out (E-recloop-12). The node also says so for everything `stop` or a
    /// change of the audio route takes off it unplayed: an earlier run's end is dropped, and so is one the engine and
    /// the node's own clock do not bear out.
    private func played(run number: Int) {
        guard let running = run, running.number == number, let file, audio.isRunning, node.isPlaying else { return }
        if let lap = running.plan.lap {
            Self.schedule(lap, of: file, on: node, then: Self.told(run: number, to: self))
            return
        }
        _ = heardPlace()
        let slack = Int64(sampleRate * (Self.endSlack + running.latency * Double(unit.rate)))
        guard (run?.furthest ?? 0) + slack >= Int64(running.plan.first.count) else { return }
        if running.plan.rounds {
            rest()
        } else {
            end()
            show(.stopped)
            halt = .ended
        }
    }

    /// A lap ended with a pause set: the sound waits the pause at the lap's start, counted from the lap's last frame
    /// heard (E-recloop-12), then goes round again. Changes the place and the laps; starts the wait.
    private func rest() {
        close(at: passage.lowerBound, laps: 1)
        let flush = Int64(silence?.frameLength ?? 0)
        let pause = RecordingRun.wait(lapPause, flush: flush, held: held, rate: sampleRate, speed: Double(unit.rate))
        resting = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(pause))
            guard !Task.isCancelled, let self else { return }
            self.resting = nil
            self.start()
            self.show(self.run == nil ? .stopped : .playing)
        }
    }

    /// What played was heard to its end: the sound stops, back at its start, the segment's or the recording's (E-recloop-10).
    /// Changes the place.
    private func end() {
        close(at: passage.lowerBound)
    }

    /// The run or the pause between laps under way ends where the sound is heard, and the place waits there (in the
    /// pause, at the lap's start, where it already is). Changes the place and the laps.
    private func settle() {
        resting?.cancel()
        resting = nil
        guard run != nil else { return }
        let heard = heardPlace()
        let at = run?.plan.goesOn(from: heard, loop: loop) ?? heard
        close(at: at.frame, laps: at.laps)
        // What the unit still holds of the sound is dropped: a pause is silent at once, also at a quarter of the speed.
        // A lap or the file that ended by itself (`rest`, `end`) was played out through it first (E-recloop-12).
        unit.reset()
    }

    private func close(at frame: Int64, laps gone: Int = 0) {
        run = nil
        node.stop()
        place = frame
        lapsBefore += gone
    }

    /// The transport as the views read it.
    private func show(_ transport: TransportState) {
        // E-recloop-7: the pause between laps is part of the playing: Play shows its pause, and a press ends the wait.
        let shown = resting != nil ? .playing : transport
        if state != shown { state = shown }
    }

    /// The frame heard now and the laps of this run, by the node's own clock: the frames it has played since the run
    /// began (frames of the file, whatever the speed), moved on from the last render and less the latency, never back.
    private func heardPlace() -> (frame: Int64, laps: Int) {
        guard var running = run else { return (place, 0) }
        if let rendered = node.lastRenderTime, rendered.isSampleTimeValid,
           let played = node.playerTime(forNodeTime: rendered), played.isSampleTimeValid {
            let since = rendered.isHostTimeValid ? CACurrentMediaTime() - AVAudioTime.seconds(forHostTime: rendered.hostTime) : 0
            let heard = RecordingRun.heard(
                played: played.sampleTime, since: since, latency: running.latency, held: held, perSecond: sampleRate * Double(unit.rate)
            )
            // Never more than the time since the run began holds at the fastest speed: the node's clock is not trusted
            // for more, as before its first render of the run.
            let most = Int64((CACurrentMediaTime() - running.began) * sampleRate * Self.fastest)
            running.furthest = max(running.furthest, min(heard, most))
            run = running
        }
        return running.plan.place(after: running.furthest)
    }

    /// `frames` of silence in the file's format, for the node to play out the stretch unit; nil when none can be made.
    private static func silence(lasting frames: Int64, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(clamping: max(1, frames))) else { return nil }
        buffer.frameLength = buffer.frameCapacity
        for channel in UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList) {
            if let data = channel.mData { memset(data, 0, Int(channel.mDataByteSize)) }
        }
        return buffer
    }

    /// A call, Siri or another app's sound took the audio, the app went to the background or the headphones went
    /// (`EngineKeeper`): the sound pauses where it was heard and plays on only from Play.
    private func interrupted() {
        guard state != .stopped else { return }
        perform([.pause])
        halt = .interrupted
    }

    /// The audio route changed under a sound that plays (headphones plugged in): the engine stopped and took the node's
    /// queue with it, so the run starts anew from where it was heard, as the notes play on (E-recloop-11), or shows
    /// paused while the engine cannot run.
    private func engineChanged() {
        guard !shutDown else { return }
        restart()
    }
}
