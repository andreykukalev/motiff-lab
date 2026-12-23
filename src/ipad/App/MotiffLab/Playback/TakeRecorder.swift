import AVFoundation
import Foundation

/// What a take's run needs of the microphone (`TakeRun`); the tests give one that records nothing.
@MainActor
protocol TakeMicrophone {
    func prepare() async -> TakeRecorder.Problem?
    func record(after seconds: Double) -> Bool
    func again() -> Bool
    func cancel()
    func stop() -> TakeRecorder.Recorded?
}

/// The microphone for a take (2.0 stage 3; brief 4.9.6): records the musician's own playing into a sound file in the
/// iPad's temporary folder, from `record` to `stop`: ready first (`prepare`), so a take after a count begins at its
/// moment. The audio session turns to recording only for the take and goes back
/// to playback after it, the engines that stopped as the microphone came in told to start again (as `Dictation` does).
/// The sound stays on this iPad: nothing here sends it anywhere. No view, no words and nothing kept belong here; the
/// caller keeps the file (`TakesStore`) or deletes it.
@MainActor
final class TakeRecorder: TakeMicrophone {
    /// Why no take is being recorded.
    enum Problem: Equatable, Sendable {
        /// The musician did not allow the microphone.
        case denied
        /// The iPad has no microphone to record from now, or the recording did not start.
        case failed
    }

    /// A take as recorded: its sound's file and how long it is.
    struct Recorded: Equatable, Sendable {
        let file: URL
        let milliseconds: Int
    }

    private var recorder: AVAudioRecorder?

    /// Asks for the microphone the first time, then makes the recording ready to begin (`record`). Changes the audio
    /// session's category; nil once it is ready.
    func prepare() async -> Problem? {
        guard recorder == nil else { return nil }
        guard await AVAudioApplication.requestRecordPermission() else { return .denied }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .mixWithOthers])
            try session.setActive(true)
            recorder = try Self.recorder()
            return nil
        } catch {
            giveSoundBack()
            return .failed
        }
    }

    /// Begins the take `seconds` from now (0: at once), after `prepare`; whether it does.
    func record(after seconds: Double) -> Bool {
        guard let recorder else { return false }
        return seconds > 0 ? recorder.record(atTime: recorder.deviceCurrentTime + seconds) : recorder.record()
    }

    /// A take begun, or waiting for its moment, is thrown away, and another is made ready in its place; whether it is.
    func again() -> Bool {
        discard()
        recorder = try? Self.recorder()
        return recorder != nil
    }

    /// Nothing is kept of the take, and the sound goes back to playback. Changes the audio session's category and posts
    /// `EngineKeeper.soundReturned`.
    func cancel() {
        guard recorder != nil else { return }
        discard()
        giveSoundBack()
    }

    private func discard() {
        recorder?.stop()
        recorder?.deleteRecording()
        recorder = nil
    }

    private static func recorder() throws -> AVAudioRecorder {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: AVAudioSession.sharedInstance().sampleRate,
            AVNumberOfChannelsKey: 1, AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]
        let recorder = try AVAudioRecorder(url: file, settings: settings)
        guard recorder.prepareToRecord() else { throw CocoaError(.fileWriteUnknown) }
        return recorder
    }

    /// Stops the take and gives the sound back to playback; nil when nothing was being recorded or nothing was heard.
    /// Changes the audio session's category and posts `EngineKeeper.soundReturned`.
    func stop() -> Recorded? {
        guard let recorder else { return nil }
        let milliseconds = Int((recorder.currentTime * Self.thousand).rounded())
        recorder.stop()
        self.recorder = nil
        giveSoundBack()
        guard milliseconds > 0 else {
            try? FileManager.default.removeItem(at: recorder.url)
            return nil
        }
        return Recorded(file: recorder.url, milliseconds: milliseconds)
    }

    /// The milliseconds of a second.
    private static let thousand = 1000.0

    private func giveSoundBack() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        // The score's and the metronome's engines stopped as the microphone came in: they start again.
        NotificationCenter.default.post(name: EngineKeeper.soundReturned, object: nil)
    }
}
