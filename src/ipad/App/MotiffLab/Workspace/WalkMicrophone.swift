import Foundation

/// The microphone of a take: the iPad's own (`TakeRecorder`) unless the UI tests' walk asks for one that needs no one to
/// allow it and no one to play (`-ml-screens-microphone`, Debug builds only).
enum WalkMicrophone {
    /// The walk's, where the launch asks for it; else nil. A unit test sets its own.
    @MainActor static var asked: (any TakeMicrophone)? = {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-ml-screens-microphone") ? PretendedMicrophone() : nil
        #else
        return nil
        #endif
    }()
}

#if DEBUG
/// Always allowed; what it «records» is a tone as long as the take was without its pauses, in the recorder's own way (`TakeSound`).
@MainActor
final class PretendedMicrophone: TakeMicrophone {
    var lost: @MainActor () -> Void = {}
    private var file: URL?
    private var began: Date?
    /// The seconds before the pause that is or was.
    private var before = 0.0

    func prepare(_ file: URL) async -> TakeRecorder.Problem? {
        self.file = file
        before = 0
        return nil
    }

    func record(after seconds: Double) -> Bool {
        began = Date(timeIntervalSinceNow: seconds)
        return true
    }

    func pause() {
        before -= began?.timeIntervalSinceNow ?? 0
        began = nil
    }

    func goOn() -> Bool { record(after: 0) }

    func again() -> Bool {
        began = nil
        return true
    }

    func cancel() { (file, began) = (nil, nil) }

    func stop() -> Bool {
        pause()
        guard let file else { return false }
        self.file = nil
        let samples = Int(max(before.rounded(), 1) * TakeSound.rate)
        let tone = RecordingSeed.tone(seconds: samples / Int(RecordingSound.sampleRate) + 1, swell: 2).prefix(samples).map { Float($0) / Float(Int16.max) }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        return (try? TakeSound.data(tone).write(to: file)) != nil
    }
}
#endif
