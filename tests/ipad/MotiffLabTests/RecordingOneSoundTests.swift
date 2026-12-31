import AVFoundation
import XCTest
@testable import MotiffLab

/// One sound of a recording by itself (#1453; test 52; canvas ZV-13): how it is cut and how it comes again.
@MainActor
final class RecordingOneSoundTests: RecordingPlayerTestCase {
    func testASoundIsTakenALittleEarlyAndFallsToSilence() {
        let cut = RecordingOneSoundCut(1_000..<4_000, frames: 100_000, rate: 10_000, speed: 1)
        XCTAssertEqual(cut.whole, 9_800..<39_800, "as much earlier at its end, so the next one is not heard")
        XCTAssertEqual(cut.head, 9_800..<19_800)
        XCTAssertEqual(cut.tail, 29_800..<39_800)
        XCTAssertEqual(cut.share(at: 9_800), 0, "no click")
        XCTAssertEqual(cut.share(at: 20_000), 1)
        XCTAssertEqual(cut.share(at: 39_799), 0, "no click")
        XCTAssertEqual(cut.share(at: 39_799 - 375), 0.5, accuracy: 0.01, "75 ms down")
        let slow = RecordingOneSoundCut(1_000..<4_000, frames: 100_000, rate: 10_000, speed: 0.5)
        XCTAssertEqual(slow.share(at: 39_799 - 375), 1, accuracy: 0.01, "75 ms of the listener's at half the speed")
    }

    func testAShortSoundAndTheRecordingsEnds() {
        let short = RecordingOneSoundCut(0..<100, frames: 100_000, rate: 10_000, speed: 1)
        XCTAssertEqual(short.whole, 0..<800, "nothing before the recording")
        XCTAssertEqual(short.head, short.whole)
        XCTAssertTrue(short.tail.isEmpty)
        XCTAssertEqual(RecordingOneSoundCut(9_500..<10_000, frames: 100_000, rate: 10_000, speed: 1).whole.upperBound, 100_000,
                       "nothing starts at the recording's end")
    }

    func testTheSoundComesAgainAfterItsSilenceWithTheCursorAtItsStart() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.hear(one: 500..<800, again: true)
        XCTAssertEqual(player.state, .playing)
        XCTAssertEqual(player.heard, 500)
        try await Task.sleep(for: .seconds(1.2))
        XCTAssertEqual(player.state, .playing, "the silence is part of it")
        XCTAssertEqual(player.heard, 500, "the cursor stands")
        player.comes(again: false)
        XCTAssertEqual(player.state, .stopped, "turned off in the silence it is over")
        XCTAssertEqual(player.heard, 500)
        XCTAssertNil(player.halt)
    }

    func testOnceItIsHeardOnce() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.hear(one: 500..<800, again: false)
        await until { player.state == .stopped }
        XCTAssertEqual(player.state, .stopped)
        XCTAssertEqual(player.heard, 500)
    }

    func testAnythingElseEndsIt() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.hear(one: 500..<800, again: true)
        player.apply(.press)
        XCTAssertEqual(player.state, .stopped)
        XCTAssertEqual(player.heard, 500)
        player.hear(one: 500..<800, again: true)
        player.leaveOne()
        XCTAssertEqual(player.state, .stopped)
        player.apply(.press)
        await until { player.heard > 900 }
        XCTAssertGreaterThan(player.heard, 900, "Play plays the recording again")
    }
}
