import AVFoundation
import Combine
import Foundation
import QuartzCore

/// Playing a piece (decision record 0019 section 2.1): `AVAudioEngine` with an `AVAudioSourceNode` that runs
/// `PlaybackEngine`, the Swift port of the web's engine, over music-core's playback score. The audio session's playback
/// category plays with the silent switch on.
@MainActor
final class Player: ObservableObject {
    /// The Reference plays its own short scores through one too.
    typealias Renderer = EngineRenderer

    @Published private(set) var state = TransportState.stopped
    /// The tick being heard now, about 30 times a second while playing.
    @Published private(set) var tick = 0.0
    /// The bars' starts and printed numbers, in time order; empty before the score is read.
    var barNumbers: [(start: Double, number: Int)] { barBeats.bars.map { (start: $0.start, number: $0.number) } }
    /// Where the piece's notes start, each start once, in no order; empty before the score is read.
    private(set) var noteStarts: Set<Double> = []

    /// The printed number of the bar that holds the tick; nil before the score is read.
    func barNumber(at tick: Double) -> Int? {
        barBeats.bars.last { $0.start <= tick }?.number ?? barBeats.bars.first?.number
    }
    @Published private(set) var ready = false
    /// That the sound or an instrument's samples could not be loaded: the interface says so in the player's language, not
    /// the engine's or music-core's English (v1.4 r-1b).
    @Published private(set) var soundFailed = false
    /// The playback tempo and the piece's (#511 section 17): an object of its own, so that the pill's tempo control observes
    /// it alone and is not drawn again with every position report while playing; a change applies to the engine at once.
    let tempo = TempoSetting()
    /// The count before the music while one goes (brief 4.4.16), an object of its own as the tempo is.
    let counting = CountInBeats()
    /// The engine's clicks while the piece plays, where the metronome's pattern has them over its bars: the metronome's
    /// (`Metronome.shared`) to set while it runs, nil while it does not; its own clicks are silent then (#521 section 15).
    var clicks: ClickTrack? { didSet { send(.metronome(clicks)) } }

    init() {
        ProbeCounts.shared.add("player")
        tempo.changed = { [weak self] share in
            guard let self else { return }
            self.send(.rate(share))
            Metronome.shared.paceChanged(self)
        }
    }

    deinit {
        ProbeCounts.shared.add("player", -1)
    }

    /// What of the piece sounds (PlayerSound): the hands, the rhythm alone, the guitar version and its voices, the key.
    /// A change applies at once, also while playing, and the loop and the place stay.
    @Published var sound = PlayerSound() {
        didSet { if oldValue != sound { soundApplied = Task { await applyNotes() } } }
    }
    /// Done once the engine has the notes of the `sound` last set: what starts them at once waits for it.
    private(set) var soundApplied: Task<Void, Never>?
    /// The instrument every note the player plays sounds with: the piano, or the guitar a guitar version plays with
    /// (v1.9 з-1). A change applies at once, also while playing: the notes sounding ring on, the next ones take it, and the
    /// loop and the place stay. Its samples are read the first time it is chosen; samples that cannot be read are
    /// `soundFailed`, and the sound stays as it was.
    @Published var instrument = Instrument.piano {
        didSet { if oldValue != instrument { Task { await applyInstrument() } } }
    }
    /// The instrument whose samples the engine was sent last, nil before the sound loads: what the notes sound with.
    private(set) var sounding: Instrument?
    /// Which hands the piece's notes carry, and whether any was inferred, from music-core's playback score.
    @Published private(set) var handsHeld = HandsHeld()
    /// The piece's tempos, beats and bars, from music-core's playback score; nil before it is read.
    private var timeline: PlaybackTimeline?
    /// The beat lines of the piece in ticks: what a selection by beats snaps to (#349).
    var beatLines: [Double] { timeline?.beats.map(\.at) ?? [] }
    /// The piece played, for hearing one hand alone.
    private(set) var piece: Int32?
    /// The piece's project id, by which the metronome keeps its tempo on the device.
    private(set) var pieceKey: String?
    /// The beats the metronome counts in the first bar's meter: three in 3/8, two in 6/8.
    var firstBarBeats: Int? {
        timeline?.bars.first.map { Int($0.beatTicks * $0.beatsPerBar / $0.countTicks) }
    }

    private let audio = AVAudioEngine()
    private var renderer: Renderer?
    private var last: Renderer.Stamped?
    private var polling: Task<Void, Never>?
    /// Starts the engine again after a call, Siri, AirPods or dictation stopped it (EngineKeeper); none once shut down.
    private var keeper: EngineKeeper?
    /// Whose the sound is, from the piece's screen (`rests`, `shutdown`).
    private enum Stand {
        case sounds
        /// Another piece has the sound: the engine and the clock stand, nothing starts, and all that was chosen stays.
        case rests
        /// The screen has gone: a load still on its way starts nothing (#582 item 2: a view switched while the notes were
        /// loading left a player clicking the metronome for a screen no longer there).
        case gone
    }

    private var stand = Stand.sounds

    /// Starts the audio, loads the instrument chosen and the piece's playback score from music-core; the metronome follows
    /// its piece tempo, kept under `key`.
    func load(piece: Int32, key: String? = nil) async {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)

            let sampleRate = audio.outputNode.outputFormat(forBus: 0).sampleRate
            let renderer = Renderer(sampleRate: sampleRate > 0 ? sampleRate : 48_000)
            self.renderer = renderer
            guard let format = AVAudioFormat(standardFormatWithSampleRate: renderer.sampleRate, channels: 2) else {
                throw PlayerError(message: "No audio format at \(renderer.sampleRate) Hz.")
            }
            let node = Self.sourceNode(format: format, renderer: renderer)
            audio.attach(node)
            audio.connect(node, to: audio.mainMixerNode, format: format)
            try audio.start()
            // An interruption, the app gone to the background and the headphones gone pause the music where it is; the engine
            // starts again after an interruption, and after a route change.
            keeper = EngineKeeper(audio, wanted: { [weak self] in self?.stand != .rests }) { [weak self] in self?.interrupted() }

            let sound = instrument
            let reading = Task.detached(priority: .userInitiated) { try sound.samples() }
            let asked = notesRequest
            let answer = await PieceCore(piece: piece).playback(asked)
            let regions = try await reading.value
            guard stand != .gone else {
                keeper = nil
                audio.stop()
                return
            }
            guard let score = answer.value.map(PlaybackScore.init) else {
                throw PlayerError(message: answer.message ?? "music-core gave no playback score.")
            }
            renderer.send(.samples(regions))
            sounding = sound
            renderer.send(.timeline(score.timeline))
            renderer.send(.rate(tempo.share))
            read(score, of: piece)
            renderer.send(.source(id: "piece", notes: score.notes))
            renderer.send(.activeSources(["piece"]))
            ready = true
            soundFailed = false
            pieceKey = key
            if stand == .rests { audio.pause() } else { goOn() }
            // Another instrument, or other notes, were chosen while the sound loaded: they sound from now on.
            if instrument != sound { await applyInstrument() }
            if notesRequest != asked { await applyNotes() }
        } catch {
            soundFailed = true
        }
    }

    func toggle() {
        send(state == .stopped ? .play : .pause)
    }

    /// Moves to a place in the piece without starting or stopping, as a place of a fact chosen in Insights asks.
    func seek(to tick: Double) {
        send(.seek(tick))
    }

    /// A key pressed on the lanes' keyboard sounds at once, over the music too, until it is let go (brief 4.4.9).
    func press(_ pitch: Int, down: Bool) {
        send(down ? .noteOn(pitch: pitch, velocity: 80) : .noteOff(pitch: pitch))
    }

    /// The passage that loops, in ticks; nil when nothing loops.
    @Published private(set) var loop: Range<Double>?

    /// Loops a passage and plays it from its start, or from `start` when given, or stops looping (0018 section 7: a selection
    /// loops the selection). With `play` false the loop is set and waits for Play, as a resumed piece's does (#327). With
    /// `once` the passage plays through once and stops at its end, back at its start (the selection Play without Loop).
    func setLoop(_ range: Range<Double>?, from start: Double? = nil, play: Bool = true, once: Bool = false) {
        applyLoop(range, once: once)
        guard let range else { return }
        if let start {
            send(.seek(start))
        } else if !range.contains(tick) {
            send(.seek(range.lowerBound))
        }
        if play && state == .stopped { send(.play) }
    }

    /// The engine loops a passage, or nothing, and the place stays.
    private func applyLoop(_ range: Range<Double>?, once: Bool = false) {
        loop = range
        // Notes heard alone (the circle's scale) give way to the piece, or the variation, as any other loop comes.
        if hearingAlone {
            alone = nil
            send(.activeSources([hearing == .variation ? Self.variationSource : Self.pieceSource]))
            send(.removeSource(Self.aloneSource))
        }
        // Alternating is a loop of its own: another loop, or none, ends it and the original sounds on.
        if hearing == .alternate {
            hearing = .original
            send(.activeSources([Self.pieceSource]))
        }
        guard let range else {
            send(.loopOff)
            return
        }
        tempo.endRamp(unlessLooping: range)
        send(.loop(start: range.lowerBound, end: range.upperBound, once: once))
    }

    // MARK: - The playback model (version 0.5.2, #495 UX-10; «Два указателя и режимы»)

    /// The selection as the range it plays (the model's S), the player's copy of the score's: the player owns it and Цикл,
    /// and the views only read them (PlaybackModel).
    @Published private(set) var selection: Range<Double>?

    /// Цикл: the selection loops while it is on, and Play keeps the position inside it. It turns on by itself when a
    /// selection appears, and is kept while there is none.
    @Published private(set) var cycle = true

    /// The position put outside the selection by a tap with Цикл on (the model's lead-in, `PlaybackModel.State.leadIn`):
    /// Play plays from it into the selection.
    @Published private(set) var leadIn = false

    /// The piece's beats as bar.beat, from music-core's playback score: the pill's and the roll's words for a place.
    private(set) var barBeats = BarBeats()

    /// The position as bar.beat, "16.2"; empty before the score is read.
    var placeLabel: String {
        barBeats.at(tick)?.text ?? ""
    }

    /// The model's state now: the selection and Цикл are the player's, the position and the transport the engine's.
    var model: PlaybackModel.State {
        PlaybackModel.State(selection: selection, loop: cycle, tick: tick, transport: state, leadIn: leadIn, once: placeOnce)
    }

    /// With Цикл off the selection sounds once and the sound stops there (the model's `once`): while «Падающие ноты» is open.
    private var placeOnce = false
    /// The sound came to the end of what it plays once, or of the piece, and stopped; told before the position moves on.
    let ended = PassthroughSubject<Void, Never>()

    /// A playhead held by the pen or a finger now (T14–T16, PlayheadDrag.swift); nil while none is.
    var drag: PlayheadDrag?

    /// One event of the playback model: the engine gets its steps, and the selection and Цикл become what the model says;
    /// the position and the transport come back from the engine. A drag gives the state as it holds it (`from`). Returns the
    /// state the model expects once the engine has the steps. With the metronome on, a start by Play is counted first, any
    /// other only when `counted` says so.
    @discardableResult
    func apply(_ event: PlaybackModel.Event, from given: PlaybackModel.State? = nil, counted: Bool? = nil) -> PlaybackModel.State {
        if hearingAlone, case .once(let on) = event {
            // The window alone does not end notes heard alone; their end puts the piece back by this.
            placeOnce = on
            return model
        }
        let decided = PlaybackModel.next(given ?? model, event)
        selection = decided.state.selection
        cycle = decided.state.loop
        leadIn = decided.state.leadIn
        placeOnce = decided.state.once
        tempo.endRamp(unlessLooping: PlaybackModel.engineLoop(decided.state))
        if hearingAlone, decided.steps.contains(where: { $0 != .pause }) {
            // The musician's step takes the player: notes heard alone give way, and the piece plays on from there.
            alone = AloneSound(before: nil)
            perform([PlaybackModel.loopStep(decided.state)])
        }
        perform(decided.steps, counted: (counted ?? (event == .press)) && counts)
        return decided.state
    }

    /// The score's selection as it is now: the model takes it (T9–T11), and
    /// the engine loops what the model says again, in place of the loop another owner gave it.
    func hold(selection range: Range<Double>?) {
        apply(.select(range))
        let wanted = PlaybackModel.engineLoop(model)
        if wanted != loop { perform([PlaybackModel.loopStep(model)]) }
    }

    /// A tap on the roll's bars or strips (T12): the position goes there, playing on from there when it plays, and Цикл
    /// turns off when it leaves the selection; `play` starts it from there. A tap on the score's beat is `place`.
    func go(to at: Double, play: Bool) {
        apply(.seek(at))
        if play && state == .stopped {
            perform([.play])
        }
    }

    /// Whether a start is counted: the metronome counts, in a piece whose bars and tempo are known.
    private var counts: Bool { Metronome.shared.counts && tempo.reading?.known == true }

    /// The count to a start at `tick`, as the notes would go there or at the metronome's `beatsPerMinute`; nil in a piece whose
    /// bars and tempo are not known.
    func count(to tick: Double, beatsPerMinute: Int?) -> CountInReport? {
        tempo.reading?.known == true ? timeline?.count(to: tick, rate: tempo.share, beatsPerMinute: beatsPerMinute) : nil
    }

    /// How fast the notes at `tick` go by at the tempo played now, in ticks a second; nil before the piece's sound is read.
    func pace(at tick: Double) -> Double? {
        timeline?.ticksPerSecond(at: tick).map { $0 * tempo.share }
    }

    /// The model's steps to the engine; its loop goes through applyLoop, so `loop` says what the engine loops. With
    /// `counted` a start is counted first.
    func perform(_ steps: [TransportStep], counted: Bool = false) {
        for step in steps {
            switch step {
            case .pause:
                send(.pause)
            case .play:
                send(.start(counted: counted))
            case .seek(let at):
                send(.seek(at))
            case .loop(let range):
                applyLoop(range)
            case .once(let range):
                // `loop` says what goes round, and nothing does.
                applyLoop(nil)
                send(.loop(start: range.lowerBound, end: range.upperBound, once: true))
            case .loopOff:
                applyLoop(nil)
            case .scrub(let from, let to):
                send(.scrub(from: from, to: to))
            case .scrubEnd:
                send(.scrubEnd)
            }
        }
    }

    /// What sounds (0018 section 7, Original / Variation / Alternate): the piece, the piece with the variation being tried
    /// in place, or the two looping one after the other.
    enum Hearing: Equatable {
        case original, variation, alternate
    }

    @Published private(set) var hearing = Hearing.original
    /// Whether a variation is there to hear.
    @Published private(set) var hasVariation = false
    /// Whether what stands in the variation's place is another version of the piece (0022, section 5):
    /// then the switch reads Notes / Version / Alternate.
    @Published private(set) var secondIsVersion = false

    /// The piece with the variation in place (music-core's `playback` of `inPlace`), or with `version` another version's
    /// notes (`playback` of `version`); nil when it is left: the original sounds again, looping where it looped.
    func setVariation(_ notes: [PlaybackNote]?, version: Bool = false) {
        guard let notes else {
            guard hasVariation else { return }
            hasVariation = false
            secondIsVersion = false
            send(.activeSources([Self.pieceSource]))
            send(.removeSource(Self.variationSource))
            if hearing == .alternate, let loop { send(.loop(start: loop.lowerBound, end: loop.upperBound)) }
            hearing = .original
            return
        }
        send(.source(id: Self.variationSource, notes: notes))
        hasVariation = true
        secondIsVersion = version
    }

    /// Hears the original, the variation, or the two one after the other, looping `range` and playing from its start
    /// when it was still or elsewhere.
    func hear(_ next: Hearing, over range: Range<Double>) {
        guard next == .original || hasVariation else { return }
        if hearingAlone {
            alone = nil
            send(.removeSource(Self.aloneSource))
        }
        hearing = next
        switch next {
        case .original:
            send(.activeSources([Self.pieceSource]))
            setLoop(range)
        case .variation:
            send(.activeSources([Self.variationSource]))
            setLoop(range)
        case .alternate:
            loop = range
            let passes = [Self.pieceSource, Self.variationSource].map { LoopPass(ids: [$0], start: range.lowerBound, end: range.upperBound) }
            send(.alternate(passes))
            if state == .stopped { send(.play) }
        }
    }

    private static let pieceSource = "piece"
    private static let variationSource = "variation"
    private static let aloneSource = "alone"

    /// Notes heard in place of the piece's own, until they end or the player stops them; nil while none are.
    @Published private(set) var alone: AloneSound?
    var hearingAlone: Bool { alone != nil }

    /// Hears notes on their own in place of the piece, once from their start; the next loop, or none, brings the piece's
    /// own back. `before` is how the piece stood, for who puts it back (PolkaHeardAlone).
    func hearAlone(_ notes: [PlaybackNote], over range: Range<Double>, before: PlaybackModel.State?) {
        setLoop(nil)
        send(.source(id: Self.aloneSource, notes: notes))
        send(.activeSources([Self.aloneSource]))
        alone = AloneSound(before: before)
        // Testing (2026-11-06): the scale went round with no way to stop it. It plays once and stops at its end.
        send(.loop(start: range.lowerBound, end: range.upperBound, once: true))
        send(.seek(range.lowerBound))
        if state == .stopped { send(.play) }
    }

    /// Stops notes heard alone: the piece, or the variation, sounds again where it was.
    func stopAlone() {
        guard hearingAlone else { return }
        send(.pause)
        setLoop(nil)
    }

    /// Other notes in place of the piece's, as another row's of the draft's sheet: what plays plays on over the selection and from the tick
    /// `onward` says, asked as they give way, `tick` still the old ones'. The engine gets all of it at once: never the new notes at the old place.
    /// With nil of `onward` the notes are of the same music, as a try put into the piece: the place and what goes round stay.
    func reload(piece: Int32, onward: () -> (selection: Range<Double>, tick: Double)? = { nil }) async {
        let asked = notesRequest
        let answer = await PieceCore(piece: piece).playback(asked)
        guard let score = answer.value.map(PlaybackScore.init) else { return }
        let next = onward()
        read(score, of: piece)
        renderer?.together {
            send(.timeline(score.timeline))
            send(.source(id: Self.pieceSource, notes: score.notes))
            guard let next else { return }
            hold(selection: next.selection)
            if abs(next.tick - tick) >= 1 { apply(.seekInLoop(next.tick)) }
        }
        if let next { (last, tick) = (nil, next.tick) }
        Metronome.shared.pieceChanged(self)
        if asked != notesRequest { await applyNotes() }
    }

    /// Keeps what the views and the metronome read of the `piece` from music-core's `score` of it.
    private func read(_ score: PlaybackScore, of piece: Int32) {
        self.piece = piece
        tempo.reading = score.tempo
        noteStarts = Set(score.notes.map(\.onset))
        timeline = score.timeline
        barBeats = score.barBeats
        handsHeld = score.hands
    }

    /// The piece's notes for the hands, or the guitar version's for the voices, in place of those that sounded (#328).
    private func applyNotes() async {
        guard let piece else { return }
        let chosen = notesRequest
        let answer = await PieceCore(piece: piece).playback(chosen)
        // Another choice, or other notes, came while music-core answered: the newer one sends its own notes.
        guard chosen == notesRequest, piece == self.piece, let score = answer.value.map(PlaybackScore.init) else { return }
        send(.source(id: Self.pieceSource, notes: score.notes))
    }

    /// The chosen instrument's samples to the engine, read first if they never were; nothing before the sound has loaded
    /// (`load` sends the instrument chosen by then) or once a newer choice came while they were read.
    private func applyInstrument() async {
        guard ready else { return }
        let chosen = instrument
        let regions: [SampleRegion]
        do {
            // Read once for the app (Instrument.samples), so a switch back sends them again without reading the files.
            regions = try await Task.detached(priority: .userInitiated) { try chosen.samples() }.value
        } catch {
            if chosen == instrument && stand != .gone { soundFailed = true }
            return
        }
        guard chosen == instrument, stand != .gone else { return }
        send(.samples(regions))
        sounding = chosen
    }

    /// The metronome follows this piece, and the views the engine.
    private func goOn() {
        Metronome.shared.attach(self)
        startPolling()
    }

    /// Another piece takes the screen, and the sound with it: what plays stops where it is, and the engine and the clock stand until
    /// the piece comes back, as they were. The clock stands once it has told that the sound stopped.
    func rests(_ on: Bool) {
        guard stand != .gone, on != (stand == .rests) else { return }
        stand = on ? .rests : .sounds
        guard ready else { return }
        guard on else {
            keeper?.restart()
            return goOn()
        }
        letGo()
        send(.pause)
        Metronome.shared.detach(self)
        Task {
            for _ in 0..<10 where state != .stopped { try? await Task.sleep(for: .milliseconds(33)) }
            guard stand == .rests else { return }
            polling?.cancel()
            polling = nil
            audio.pause()
        }
    }

    /// A playhead held as the screen goes is let go where it is: what the drag sounds fades, the pause ends the rest.
    private func letGo() {
        if drag != nil { send(.scrubEnd) }
        drag = nil
    }

    /// Stops the sound and the audio engine; the screen calls this when it closes.
    func shutdown() {
        stand = .gone
        letGo()
        polling?.cancel()
        polling = nil
        send(.pause)
        keeper = nil
        audio.stop()
        ready = false
        Metronome.shared.detach(self)
    }

    /// The node that pulls blocks from the engine. It is made outside the main actor: its block runs on the audio thread.
    nonisolated private static func sourceNode(format: AVAudioFormat, renderer: Renderer) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frameCount, buffers in
            renderer.render(UnsafeMutableAudioBufferListPointer(buffers), frames: Int(frameCount))
            return noErr
        }
    }

    /// A message to the engine. Play first activates the audio session and starts the audio engine again if the system
    /// stopped it and never said it may start (an interruption need not end: another app's music the player left
    /// playing); while it cannot (a call goes on), Play is dropped, so the music never starts by itself when the call ends.
    private func send(_ message: EngineMessage) {
        if case .start = message, let keeper {
            keeper.restart()
            guard keeper.running, stand != .rests else { return }
        }
        renderer?.send(message)
    }

    private func startPolling() {
        polling?.cancel()
        polling = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 33_000_000)
                self?.poll()
            }
        }
    }

    private func poll() {
        guard let renderer else { return }
        let latency = audio.outputNode.presentationLatency
        let reports = renderer.takeReports()
        if reports.contains(where: { if case .ended = $0.report { true } else { false } }) { ended.send() }
        if let position = reports.last(where: { if case .position = $0.report { true } else { false } }) { last = position }
        guard let last, case .position(let position) = last.report else { return }
        tempo.stepRamp(wraps: position.laps, looping: loop)
        if state != position.state { show(position.state) }
        // After the state, which has the dots follow the notes: the first beat may come with it.
        for report in reports {
            if case .beat(let beat, _) = report.report { Metronome.shared.dots.take(beat, at: report.at + latency) }
        }
        let since = CACurrentMediaTime() - last.at - latency
        counting.show(position.countIn, after: since, music: position.state == .playing)
        let now = position.heard(after: since)
        if abs(now - tick) >= 1 {
            tick = now
        }
        // The lead-in ends once the position reaches the selection (T4–T6).
        if leadIn { leadIn = PlaybackModel.next(model, .report(tick: tick, transport: state)).state.leadIn }
    }

    /// The transport as the views show it, and what follows it: the metronome, and notes heard alone that came to their
    /// end giving way to the piece.
    private func show(_ transport: TransportState) {
        let started = state != .stopped
        state = transport
        Metronome.shared.playbackChanged(self)
        if hearingAlone && started && state == .stopped { setLoop(nil) }
    }

    /// A call, Siri or another app's sound took the audio, the app went to the background or the headphones went
    /// (EngineKeeper): the engine pauses as it starts again, and the views show it paused now, where it was heard, not
    /// playing on from the last report until then.
    private func interrupted() {
        // The reports from before it may not show the music playing again.
        renderer?.sendForgettingReports(.pause)
        last = nil
        counting.show(nil)
        // A metronome clicking with the piece stops with it, before the pause lets it click on its own.
        Metronome.shared.stopWithSystemPause(of: self)
        if state != .stopped { show(.stopped) }
    }
}

struct PlayerError: Error {
    let message: String
}
