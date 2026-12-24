import AVFoundation
import UIKit
import XCTest

@testable import MotiffLab

/// A take's count (brief 4.4.16, 4.9.6): the microphone begins half a second before the first note, and the count goes
/// with nothing recorded when the musician or the system stops it, with the metronome on too.
@MainActor
final class TakeRunTests: XCTestCase {
    /// A microphone that is always allowed, records nothing and says what was asked of it.
    private final class Microphone: TakeMicrophone {
        private(set) var ready = false
        private(set) var begins: Double?

        func prepare() async -> TakeRecorder.Problem? {
            ready = true
            return nil
        }

        func record(after seconds: Double) -> Bool {
            begins = seconds
            return true
        }

        func again() -> Bool {
            begins = nil
            return true
        }

        func cancel() {
            ready = false
            begins = nil
        }

        func stop() -> TakeRecorder.Recorded? { nil }
    }

    private let microphone = Microphone()

    override func tearDown() async throws {
        Metronome.shared.stop()
    }

    /// 2/4 from its start, at 120 beats a minute or the metronome's: a count of a second.
    private func counted() -> TakeRun {
        let timeline = PlaybackTimeline(tempos: [.init(at: 0, microsecondsPerQuarter: 500_000)], beats: [],
                                        bars: [.init(start: 0, beatTicks: 480, beatsPerBar: 2, origin: 0, countTicks: 480)], end: 1920)
        let run = TakeRun(recorder: microphone)
        run.count = { timeline.count(to: 0, rate: 1, beatsPerMinute: $0) }
        return run
    }

    private func headphonesGo() {
        NotificationCenter.default.post(
            name: AVAudioSession.routeChangeNotification, object: nil,
            userInfo: [AVAudioSessionRouteChangeReasonKey: AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue]
        )
    }

    func off_testTheMicrophoneBeginsHalfASecondBeforeTheFirstNote() async throws {
        let run = counted()
        let refused = await run.start()
        XCTAssertNil(refused)
        XCTAssertEqual(run.stage, .counting)
        XCTAssertNil(run.since, "nothing is recorded while it counts")
        await until { self.microphone.begins != nil }
        let begins = try XCTUnwrap(microphone.begins)
        XCTAssertLessThanOrEqual(begins, 0.3, "asked for shortly before its moment")
        await until { run.since != nil }
        XCTAssertNotNil(run.since)
        XCTAssertNil(run.beats.shown)
        XCTAssertNil(run.click, "no metronome clicked")
        _ = run.finish()
    }

    func off_testACountCancelledRecordsNothing() async {
        let run = counted()
        _ = await run.start()
        run.cancel()
        XCTAssertEqual(run.stage, .none)
        XCTAssertFalse(microphone.ready, "the microphone is let go")
        try? await Task.sleep(for: .milliseconds(1200))
        XCTAssertEqual(run.stage, .none, "and nothing begins where the count would have ended")
    }

    func off_testTheAppGoneToTheBackgroundLetsTheCountGo() async {
        let run = counted()
        _ = await run.start()
        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        await until { run.stage == .none }
        XCTAssertEqual(run.stage, .none)
        XCTAssertFalse(microphone.ready)
    }

    /// The metronome stops too, and the count does not begin again on a clock of its own from the speaker.
    func off_testTheHeadphonesGoneLetTheMetronomesCountGoToo() async {
        Metronome.shared.start()
        XCTAssertTrue(Metronome.shared.running)
        let run = counted()
        _ = await run.start()
        XCTAssertEqual(run.stage, .counting)
        headphonesGo()
        await until { run.stage == .none }
        try? await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(run.stage, .none, "not counted again without the metronome")
        XCTAssertFalse(microphone.ready)
        XCTAssertFalse(Metronome.shared.running)
    }

    func off_testACountThatStandsStillIsNotWaitedForForever() throws {
        let timeline = PlaybackTimeline(tempos: [.init(at: 0, microsecondsPerQuarter: 500_000)], beats: [],
                                        bars: [.init(start: 0, beatTicks: 480, beatsPerBar: 2, origin: 0, countTicks: 480)], end: 1920)
        let first = try XCTUnwrap(timeline.count(to: 0, rate: 1, beatsPerMinute: nil))
        let half = CountInReport(count: first.count, left: first.left / 2, ticksPerSecond: first.ticksPerSecond)
        XCTAssertFalse(TakeRun.stands(first, at: half, after: 0.6), "a moment behind: its engine began")
        XCTAssertFalse(TakeRun.stands(first, at: half, after: 1.4), "started again after another output came")
        XCTAssertTrue(TakeRun.stands(first, at: half, after: 1.6), "its engine did not start again")
    }
}
