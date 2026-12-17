import AVFoundation
import XCTest
@testable import MotiffLab

/// What the tests of the intake share (2.0 stage 2): a tone as a sound's file, the tiny videos bundled with the tests
/// (three seconds of a 440 Hz tone under a grey picture, and a second of picture with no sound; made with ffmpeg).
extension XCTestCase {
    /// A tone of `milliseconds` as «<name>» in a folder of its own under the temporary folder, gone after the test.
    func intakeTone(_ milliseconds: Int = 1_000, named name: String = "Take.wav", in folder: URL? = nil) throws -> URL {
        let count = Int(RecordingSound.sampleRate) * milliseconds / 1000
        let samples = (0..<count).map { Int16(8_000 * sin(Double($0) * 2 * .pi * 440 / RecordingSound.sampleRate)) }
        let folder = folder ?? FileManager.default.temporaryDirectory.appendingPathComponent("intake-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent(name)
        try RecordingSound.wav(samples[...]).write(to: url)
        return url
    }

    /// A copy of a video bundled with the tests, in a folder of its own under the temporary folder, gone after the test.
    func intakeVideo(sound: Bool = true) throws -> URL {
        final class Marker {}
        let name = sound ? "video-with-sound" : "video-without-sound"
        let bundled = try XCTUnwrap(Bundle(for: Marker.self).url(forResource: name, withExtension: "mp4"), "\(name).mp4 is bundled with the tests")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("intake-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("Concert.mp4")
        try FileManager.default.copyItem(at: bundled, to: url)
        return url
    }
}
