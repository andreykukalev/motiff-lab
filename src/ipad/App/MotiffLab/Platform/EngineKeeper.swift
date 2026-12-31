import AVFoundation
import UIKit

/// Keeps one audio engine running through what the system does to the iPad's audio (core and iPad review v0.6.5,
/// findings 1 and 2): a call, Siri, an alarm or another app's sound interrupts the session and stops the engine; AirPods,
/// a cable or dictation's microphone change the engine's configuration, which stops it too; a reset of the media services
/// stops everything. The system never starts the engine again by itself, so without this Play stays silent until the
/// piece opens again. An interruption that begins `paused` the owner (nothing goes on sounding in its head); when it ends,
/// and after a configuration change or a reset, the engine starts again as it was, without playing. Since v1.4 (a-1,
/// answers 17 and 19) the owner is `paused` too as the app goes to the background or the screen locks, so the music
/// stays paused when the player comes back, and as the headphones, a cable or AirPods it played through go, as Apple
/// advises, rather than go on from the speaker. Since v1.5 (a-2, answers 29 and 30) the metronome clicking on its own
/// stops in the same cases, and a video's sound heard before it is taken pauses (`VideoSoundSession`): its AVPlayer has
/// no engine (`engine` nil), so it hears only the pauses, the one source of them for every sound the app makes. Under
/// the app's own tests every engine kept is silent (`silent`).
@MainActor
final class EngineKeeper {
    /// Posted by the app when it gives the sound back to playback (dictation's microphone let go): every engine kept
    /// starts again if it stopped.
    static let soundReturned = Notification.Name("motiff.soundReturned")

    /// Whether the app runs under its own tests (Debug builds only: the UI walk's `-ml-screens`, or the Swift tests the app
    /// hosts): then every engine kept plays on its clock as ever but sends nothing to the speakers, and a video's sound heard
    /// plays at volume 0, so a test run on the Mac that runs the iPad workflow is not heard in the room.
    static let silent: Bool = {
        #if DEBUG
        // The walk's argument read here, not through `ScreensHook.active`, the old interface's probe (v2.0 stage 0).
        let process = ProcessInfo.processInfo
        return process.arguments.contains("-ml-screens") || process.environment["XCTestConfigurationFilePath"] != nil
        #else
        return false
        #endif
    }()

    /// Nil for a sound with no engine of its own (an AVPlayer): nothing to start again.
    private let engine: AVAudioEngine?
    private let paused: @MainActor () -> Void
    /// Whether the owner wants its engine running now (the metronome only while it clicks).
    private let wanted: @MainActor () -> Bool
    private var observers: [NSObjectProtocol] = []
    /// The owner's screen is out of sight (`stands`).
    private var standing = false

    init(
        _ engine: AVAudioEngine?, wanted: @escaping @MainActor () -> Bool = { true }, paused: @escaping @MainActor () -> Void
    ) {
        self.engine = engine
        self.wanted = wanted
        self.paused = paused
        if Self.silent { engine?.mainMixerNode.outputVolume = 0 }
        let center = NotificationCenter.default
        // Only this engine's changes: with no engine, an observer of every engine's would be wrong.
        if let engine {
            observers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.restart() }
            })
        }
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let began = EngineKeeper.began(note.userInfo)
            MainActor.assumeIsolated {
                if began { self?.paused() } else { self?.restart() }
            }
        })
        for name in [AVAudioSession.mediaServicesWereResetNotification, Self.soundReturned] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.restart() }
            })
        }
        observers.append(center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.paused() }
        })
        observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let gone = EngineKeeper.deviceGone(note.userInfo)
            MainActor.assumeIsolated {
                if gone { self?.paused() }
            }
        })
    }

    deinit {
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
    }

    /// The engine is paused, and nothing starts it, until its owner is back (false).
    func stands(_ on: Bool) {
        standing = on
        if on { engine?.pause() } else { restart() }
    }

    /// Whether an interruption's notification says it began (else it ended).
    nonisolated static func began(_ info: [AnyHashable: Any]?) -> Bool {
        guard let raw = info?[AVAudioSessionInterruptionTypeKey] as? UInt else { return false }
        return AVAudioSession.InterruptionType(rawValue: raw) == .began
    }

    /// Whether a route change's notification says the output played through went (the headphones unplugged, AirPods gone).
    nonisolated static func deviceGone(_ info: [AnyHashable: Any]?) -> Bool {
        guard let raw = info?[AVAudioSessionRouteChangeReasonKey] as? UInt else { return false }
        return AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable
    }

    /// Whether the engine runs now: after `restart`, false while a call holds the audio or the owner does not want it.
    var running: Bool { engine?.isRunning ?? false }

    /// The engine started again, when it stopped and its owner wants it; the session's category stays as it is (dictation
    /// may hold the microphone), only made active again.
    func restart() {
        guard let engine, wanted(), !standing, !engine.isRunning else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        engine.prepare()
        try? engine.start()
    }
}
