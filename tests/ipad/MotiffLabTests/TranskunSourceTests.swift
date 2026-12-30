import AVFoundation
import XCTest

@testable import MotiffLab

/// A recording heard by the network itself, as the app carries it (1.34, #1453): the app's own piano playing notes that
/// are known. Slow in the simulator, which has only the processor (tools/ipad/slow-suites.mjs).
final class TranskunSourceTests: XCTestCase {
    private struct Played {
        let keys: [Int]
        let start: Double
        let length: Double
    }

    private static let rate = 44_100.0

    /// Chords in both hands, a key struck again, a note held from one window's step into the next, and a high key. The Python
    /// package hears these fourteen and no others.
    private static let music = [
        Played(keys: [48, 64, 67, 72], start: 0.5, length: 1), Played(keys: [60], start: 2, length: 0.4), Played(keys: [60], start: 2.6, length: 0.8),
        Played(keys: [36, 55], start: 5, length: 2), Played(keys: [100], start: 8, length: 0.5), Played(keys: [45], start: 11.5, length: 3.5),
        Played(keys: [69], start: 12.95, length: 0.7), Played(keys: [62, 65, 69], start: 16, length: 1),
    ]

    /// The music played with the piano's samples, `seconds` long, as a stereo file.
    private func recording(_ seconds: Double) throws -> URL {
        let samples = try Instrument.piano.samples()
        var sound = [Float](repeating: 0, count: Int(seconds * Self.rate))
        for note in Self.music {
            for key in note.keys {
                let region = try XCTUnwrap(samples.min { abs($0.pitch - key) < abs($1.pitch - key) })
                let step = pow(2, (Double(key - region.pitch) + region.tuneCents / 100) / 12) * region.sampleRate / Self.rate
                let first = Int(note.start * Self.rate)
                let length = note.length * Self.rate
                for sample in 0..<Int(length + 0.1 * Self.rate) where first + sample < sound.count {
                    let place = Double(sample) * step
                    guard Int(place) + 1 < region.data.count else { break }
                    let share = Float(place - place.rounded(.down))
                    let value = region.data[Int(place)] * (1 - share) + region.data[Int(place) + 1] * share
                    let release = Float(max(0, min(1, 1 - (Double(sample) - length) / (0.1 * Self.rate))))
                    sound[first + sample] += 0.3 * value * release
                }
            }
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("played-\(UUID().uuidString).caf")
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: Self.rate, channels: 2))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(sound.count)))
        buffer.frameLength = AVAudioFrameCount(sound.count)
        for channel in 0..<2 {
            for (index, value) in sound.enumerated() { buffer.floatChannelData?[channel][index] = value }
        }
        try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)
        return url
    }

    func testTheNotesPlayedAreTheNotesHeard() async throws {
        let url = try recording(18)
        let source = TranskunSource()
        var heard: [Int: [HeardSpan]] = [:]
        for window in 0..<HearingWindows(milliseconds: 18_000).count {
            heard[window] = try await source.hear(HearingWindows.sound(of: window), of: url)
        }
        await source.rest()
        let notes = HearingWindows.joined(heard)
        let played = Self.music.flatMap { note in note.keys.map { (key: $0, start: note.start * 1000) } }
        XCTAssertEqual(notes.count, played.count, "\(notes)")
        for note in played {
            XCTAssertTrue(notes.contains { $0.key == note.key && abs(Double($0.start) - note.start) < 30 }, "\(note) in \(notes)")
        }
        XCTAssertEqual(Double(notes.first { $0.key == 45 }?.end ?? 0), 15_000, accuracy: 100, "held over the windows' seam")
    }

    func testAWindowsSoundIsTheRecordingsWithSilenceAroundIt() throws {
        let url = try recording(3)
        let whole = try WindowSound.read(0..<3_000, of: url, rate: 44_100)
        XCTAssertEqual(whole.count, 132_300)
        let window = try WindowSound.read(-1_000..<4_000, of: url, rate: 44_100)
        XCTAssertEqual(window.count, 220_500)
        XCTAssertEqual(window[..<44_100].map(abs).max(), 0)
        XCTAssertEqual(window[176_400...].map(abs).max(), 0)
        for sample in stride(from: 0, to: 132_300, by: 7) { XCTAssertEqual(window[44_100 + sample], whole[sample], accuracy: 1e-4) }
        let later = try WindowSound.read(2_100..<3_100, of: url, rate: 44_100)
        for sample in stride(from: 0, to: 30_000, by: 7) { XCTAssertEqual(later[sample], whole[92_610 + sample], accuracy: 1e-4) }
        XCTAssertEqual(try WindowSound.read(5_000..<6_000, of: url, rate: 44_100).map(abs).max(), 0, "past its end")
        XCTAssertThrowsError(try WindowSound.read(0..<1_000, of: url.appendingPathExtension("none"), rate: 44_100))
    }
}
