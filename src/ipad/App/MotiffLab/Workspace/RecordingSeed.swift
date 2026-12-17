import Foundation

#if DEBUG
/// `-ml-screens-recording` (the UI tests' walk, Debug builds only): the library, after `ScreensHook.start` has cleared
/// and filled it, gets a piece that is only a recording, «Этюд на слух», made as «Добавить пьесу» makes one
/// (`RecordingPiece.make`) from a tone that swells and fades, 50 seconds long: two rows of the wave on either shape of
/// the screen, loud and quiet stretches to see in them. Here, not in ScreensHook: Platform does not use Import.
enum RecordingSeed {
    static let title = "Этюд на слух"
    private static let seconds = 50
    @MainActor private static var used = false

    /// Makes the piece when the launch asks for it; once a launch.
    @MainActor
    static func make(language: String, arguments: [String] = ProcessInfo.processInfo.arguments) async {
        guard arguments.contains("-ml-screens-recording"), !used else { return }
        used = true
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("recording-seed-\(UUID().uuidString)")
        let picked = folder.appendingPathComponent("\(title).wav")
        defer { try? FileManager.default.removeItem(at: folder) }
        let written = await Task.detached(priority: .userInitiated) { () -> Bool in
            guard (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return false }
            return (try? RecordingSound.wav(tone()[...]).write(to: picked)) != nil
        }.value
        guard written else { return }
        _ = await RecordingPiece.make(picked, language: language)
    }

    /// A 440 Hz tone whose loudness goes up and down every four seconds.
    private static func tone() -> [Int16] {
        let rate = RecordingSound.sampleRate
        return (0..<Int(rate) * seconds).map { index in
            let time = Double(index) / rate
            let loudness = 1_500 + 6_500 * abs(sin(time * .pi / 4))
            return Int16(loudness * sin(time * 2 * .pi * 440))
        }
    }
}
#endif
