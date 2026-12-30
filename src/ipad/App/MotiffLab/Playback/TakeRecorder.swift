import AVFoundation
import Foundation

/// What a take's run needs of the microphone (`TakeRun`); the tests give one that records nothing.
@MainActor
protocol TakeMicrophone: AnyObject {
    /// Called when the microphone hears no more though nothing here stopped it: a call, no room left to write.
    var lost: @MainActor () -> Void { get set }
    /// Asks for the microphone the first time, then is ready to record into `file` (`TakeSound`); nil once it is.
    func prepare(_ file: URL) async -> TakeRecorder.Problem?
    /// Begins the take `seconds` from now (0: at once); whether it does.
    func record(after seconds: Double) -> Bool
    /// The take stands: nothing is recorded until `goOn`, which records on into the same one; whether it does.
    func pause()
    func goOn() -> Bool
    /// What waits for its moment, or was recorded, is thrown away and another may begin; whether it may.
    func again() -> Bool
    /// Nothing is kept and the microphone is let go.
    func cancel()
    /// The take ends, its file whole, and the microphone is let go; whether anything was recorded.
    func stop() -> Bool
}

/// The microphone for a take (2.0 stage 3; brief 4.9.6): the musician's own playing goes from it into the take's file as it is heard
/// (`TakeSink`), so nothing that ends the app loses it. It listens from `prepare` on, before the count, whose clicks its coming in would break, and
/// writes from `record`'s moment. The audio session turns to recording only for the take and goes back
/// to playback after it, the engines that stopped as the microphone came in told to start again (as `Dictation` does), so the notes can sound
/// while it records. While the take stands the microphone is off.
/// The sound stays on this iPad: nothing here sends it anywhere. No view, no words and nothing kept belong here; the
/// caller lists the take (`TakesStore`) or deletes its file.
@MainActor
final class TakeRecorder: TakeMicrophone {
    /// Why no take is being recorded.
    enum Problem: Equatable, Sendable {
        /// The musician did not allow the microphone.
        case denied
        /// The iPad has no microphone to record from now, or the recording did not start.
        case failed
    }

    var lost: @MainActor () -> Void = {}
    private var engine = AVAudioEngine()
    private var sink: TakeSink?
    private var file: URL?
    /// The microphone is to hear: not while the take stands.
    private var hears = false
    private var tapped = false
    private var observers: [NSObjectProtocol] = []

    func prepare(_ file: URL) async -> Problem? {
        guard await AVAudioApplication.requestRecordPermission() else { return .denied }
        // One asked for while the iPad was asking gives way to this.
        discard()
        self.file = file
        sink = TakeSink(file) { [weak self] in Task { @MainActor [weak self] in self?.lost() } }
        guard sink != nil, listen() else {
            cancel()
            return .failed
        }
        watch()
        return nil
    }

    func record(after seconds: Double) -> Bool {
        guard let sink, engine.isRunning else { return false }
        sink.begin(at: TakeSink.now + seconds)
        return true
    }

    func pause() {
        sink?.pause()
        hears = false
        engine.pause()
    }

    func goOn() -> Bool {
        guard let sink, listen() else { return false }
        sink.begin(at: TakeSink.now)
        return true
    }

    func again() -> Bool {
        sink?.empty()
        return sink != nil && engine.isRunning
    }

    /// Changes the audio session's category and posts `EngineKeeper.soundReturned`.
    func cancel() {
        guard sink != nil || file != nil else { return }
        discard()
        giveSoundBack()
    }

    /// Changes the audio session's category and posts `EngineKeeper.soundReturned`.
    func stop() -> Bool {
        guard let sink, let file else { return false }
        let heard = sink.close()
        self.sink = nil
        letGo()
        giveSoundBack()
        if !heard { try? FileManager.default.removeItem(at: file) }
        return heard
    }

    private func discard() {
        _ = sink?.close()
        sink = nil
        if let file { try? FileManager.default.removeItem(at: file) }
        letGo()
    }

    private func letGo() {
        file = nil
        hears = false
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        // The engine's input is made only once the session records.
        guard tapped else { return }
        tapped = false
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
    }

    // MARK: - The engine

    /// The microphone heard into the sink, as it is now; whether it is. Changes the audio session's category.
    private func listen() -> Bool {
        guard let sink else { return false }
        let session = AVAudioSession.sharedInstance()
        do {
            // Without A2DP the notes would leave Bluetooth headphones for the speaker, and be recorded.
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP, .mixWithOthers])
            try session.setActive(true)
            if engine.isRunning { engine.stop() }
            let input = engine.inputNode, format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else { return false }
            Self.tap(input, format, into: sink)
            tapped = true
            engine.prepare()
            try engine.start()
            hears = true
            // What sounds stopped as the microphone came in: it goes on.
            NotificationCenter.default.post(name: EngineKeeper.soundReturned, object: nil)
            return true
        } catch {
            return false
        }
    }

    /// The microphone's sound into `sink`, off the main thread as the engine gives it.
    private nonisolated static func tap(_ input: AVAudioInputNode, _ format: AVAudioFormat, into sink: TakeSink) {
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, time in
            let length = Double(buffer.frameLength) / format.sampleRate
            sink.hear(buffer, at: time.isHostTimeValid ? AVAudioTime.seconds(forHostTime: time.hostTime) : TakeSink.now - length)
        }
    }

    /// Follows what the system does with the microphone while there is a take: another one connected is heard on, a call takes it away.
    private func watch() {
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.changed() }
            },
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
                let began = EngineKeeper.began(note.userInfo)
                MainActor.assumeIsolated { if began, self?.hears == true { self?.lost() } }
            },
            center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.reset() }
            },
        ]
    }

    private func changed() {
        guard hears, !engine.isRunning else { return }
        sink?.part()
        if !listen() { lost() }
    }

    /// The system's sound began anew: engines made before it are no good.
    private func reset() {
        let wasHeard = hears
        observers.forEach(NotificationCenter.default.removeObserver)
        engine = AVAudioEngine()
        tapped = false
        watch()
        if wasHeard { lost() }
    }

    private func giveSoundBack() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        // The score's and the metronome's engines stopped as the microphone came in: they start again.
        NotificationCenter.default.post(name: EngineKeeper.soundReturned, object: nil)
    }
}
