import XCTest

@testable import MotiffLab

/// What the tests of the recording's player share: a player with a tone loaded.
@MainActor
class RecordingPlayerTestCase: XCTestCase {
    /// A tone of `milliseconds` as a WAV file, gone after the test.
    private func tone(_ milliseconds: Int) throws -> URL {
        let count = Int(RecordingSound.sampleRate) * milliseconds / 1000
        let samples = (0..<count).map { Int16(8_000 * sin(Double($0) * 2 * .pi * 440 / RecordingSound.sampleRate)) }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("player-\(UUID().uuidString).wav")
        try RecordingSound.wav(samples[...]).write(to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    /// A player with a tone loaded; the test shuts it down.
    func loaded(_ milliseconds: Int = 2_000) async throws -> RecordingPlayer {
        let player = RecordingPlayer()
        await player.load(try tone(milliseconds))
        let ready = player.ready
        let failure = player.failure
        XCTAssertTrue(ready, "the recording loaded (failure: \(String(describing: failure)))")
        return player
    }
}
