import AVFoundation
import XCTest

@testable import MotiffLab

/// The engine's messages and reports between the main thread and the audio thread.
final class EngineRendererTests: XCTestCase {
    /// Renders blocks of a report each, one after another, on a thread of its own until it is told to stop.
    private final class AudioThread: @unchecked Sendable {
        private let lock = NSLock()
        private var stopped = false
        private let ended = DispatchSemaphore(value: 0)

        init(_ renderer: EngineRenderer) {
            Thread.detachNewThread { [self] in
                let frames = Int(renderer.sampleRate / 30)
                var samples = [Float](repeating: 0, count: frames)
                samples.withUnsafeMutableBytes { bytes in
                    var list = AudioBufferList(
                        mNumberBuffers: 1,
                        mBuffers: AudioBuffer(mNumberChannels: 1, mDataByteSize: UInt32(bytes.count), mData: bytes.baseAddress)
                    )
                    while !lock.withLock({ stopped }) { renderer.render(UnsafeMutableAudioBufferListPointer(&list), frames: frames) }
                }
                ended.signal()
            }
        }

        func stop() {
            lock.withLock { stopped = true }
            ended.wait()
        }
    }

    /// Whether the music plays by the first position told from now on.
    private func plays(_ renderer: EngineRenderer) throws -> Bool {
        var told: Bool?
        let end = Date().addingTimeInterval(5)
        while told == nil && Date() < end {
            for stamped in renderer.takeReports() where told == nil {
                if case .position(let position) = stamped.report { told = position.state == .playing }
            }
        }
        return try XCTUnwrap(told, "a report within five seconds")
    }

    /// A pause by the system (`Player.interrupted`) is shown at once, and nothing rendered before it may show the music
    /// playing again: not the block under way either, which began before the pause was sent.
    func testNoReportFromBeforeAPauseThatForgetsThem() throws {
        let renderer = EngineRenderer(sampleRate: 48_000)
        renderer.send(.timeline(PlaybackTimeline(
            tempos: [.init(at: 0, microsecondsPerQuarter: 500_000)], beats: [], bars: [], end: 1920
        )))
        renderer.send(.loop(start: 0, end: 1920))
        let audio = AudioThread(renderer)
        defer { audio.stop() }
        for _ in 0..<500 {
            renderer.send(.play)
            while try !plays(renderer) {}
            renderer.sendForgettingReports(.pause)
            XCTAssertFalse(try plays(renderer))
        }
    }

    /// Other notes take the place of those that play (`Player.reload`): a timeline that ends before the sound's place comes with the place it goes
    /// on from, however long the two take to send, and the sound does not stop at that end between them.
    func testMessagesSentTogetherComeInOneBlock() throws {
        let renderer = EngineRenderer(sampleRate: 48_000)
        func piece(_ end: Double, from tick: Double) {
            renderer.send(.timeline(PlaybackTimeline(tempos: [.init(at: 0, microsecondsPerQuarter: 500_000)], beats: [], bars: [], end: end)))
            Thread.sleep(forTimeInterval: 0.002)
            renderer.send(.loop(start: 0, end: end))
            renderer.send(.seek(tick))
        }
        piece(3840, from: 2880)
        renderer.send(.play)
        let audio = AudioThread(renderer)
        defer { audio.stop() }
        while try !plays(renderer) {}
        for _ in 0..<100 {
            renderer.together { piece(1920, from: 960) }
            XCTAssertTrue(try plays(renderer))
            renderer.together { piece(3840, from: 2880) }
            XCTAssertTrue(try plays(renderer))
        }
    }
}
