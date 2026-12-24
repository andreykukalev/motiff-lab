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
/// Always allowed; what it «records» is a tone as long as the take was, in the recorder's own format.
@MainActor
final class PretendedMicrophone: TakeMicrophone {
    private var began: Date?

    func prepare() async -> TakeRecorder.Problem? { nil }

    func record(after seconds: Double) -> Bool {
        began = Date(timeIntervalSinceNow: seconds)
        return true
    }

    func again() -> Bool {
        began = nil
        return true
    }

    func cancel() { began = nil }

    func stop() -> TakeRecorder.Recorded? {
        guard let began else { return nil }
        self.began = nil
        let seconds = max(Int(-began.timeIntervalSinceNow.rounded()), 1)
        guard let file = WorkedTakesSeed.tone(seconds: seconds, swell: 2) else { return nil }
        return TakeRecorder.Recorded(file: file, milliseconds: seconds * 1000)
    }
}
#endif
