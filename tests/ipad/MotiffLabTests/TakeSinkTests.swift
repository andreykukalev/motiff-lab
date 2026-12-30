import AVFoundation
import XCTest

@testable import MotiffLab

/// What the microphone hears goes into the take's file from the moment asked for (`TakeSink`): not a sample before it, nothing in a pause.
final class TakeSinkTests: XCTestCase {
    private let file = FileManager.default.temporaryDirectory.appendingPathComponent("TakeSinkTests-\(UUID().uuidString)")

    override func tearDown() { try? FileManager.default.removeItem(at: file) }

    /// A tenth of a second at the file's rate.
    private func buffer() throws -> AVAudioPCMBuffer {
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: TakeSound.rate, channels: 1))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4800))
        buffer.frameLength = 4800
        for sample in 0..<4800 { buffer.floatChannelData?[0][sample] = 0.5 }
        return buffer
    }

    private func written() throws -> Int { try Data(contentsOf: file).count / MemoryLayout<Int16>.size }

    func testOnlyWhatIsHeardFromTheMomentOnIsWritten() throws {
        let sink = try XCTUnwrap(TakeSink(file) {}), sound = try buffer()
        sink.hear(sound, at: 9.9)
        sink.begin(at: 10.05)
        sink.hear(sound, at: 9.9)
        sink.hear(sound, at: 10)
        sink.pause()
        XCTAssertEqual(try written(), 2400, accuracy: 1, "from the middle of the buffer")
        sink.hear(sound, at: 10.1)
        XCTAssertEqual(try written(), 2400, accuracy: 1, "nothing while it stands")
        sink.begin(at: 10.2)
        sink.hear(sound, at: 10.2)
        XCTAssertTrue(sink.close())
        XCTAssertEqual(try written(), 7200, accuracy: 1)
    }

    /// The converter gives a buffer's last sound only when it is asked for: what was heard before the moment is not in that either.
    func testTheEndOfABufferAloneIsWritten() throws {
        let sink = try XCTUnwrap(TakeSink(file) {})
        sink.begin(at: 10.09)
        sink.hear(try buffer(), at: 10)
        XCTAssertTrue(sink.close())
        XCTAssertEqual(try written(), 480, accuracy: 1)
    }

    func testAnotherBeginningKeepsNothingOfTheFirst() throws {
        let sink = try XCTUnwrap(TakeSink(file) {})
        sink.begin(at: 10)
        sink.hear(try buffer(), at: 10)
        sink.empty()
        XCTAssertFalse(sink.close())
        XCTAssertEqual(try written(), 0)
    }
}
