import AVFoundation
import UIKit
import XCTest

@testable import MotiffLab

/// A take's count (brief 4.4.16, 4.9.6): the microphone begins half a second before the first note, and the count goes
/// with nothing recorded when the musician or the system stops it, with the metronome on too. A take on stands and goes on
/// as one (canvas TL-02), and stands by itself where the system takes the microphone.
@MainActor
final class TakeRunTests: XCTestCase {
    /// A microphone that is always allowed, records nothing and says what was asked of it.
    private final class Microphone: TakeMicrophone {
        private(set) var ready = false
        private(set) var begins: Double?
        private(set) var asked: [String] = []
        var lost: @MainActor () -> Void = {}

        func prepare(_ file: URL) async -> TakeRecorder.Problem? {
            ready = true
            return nil
        }

        func record(after seconds: Double) -> Bool {
            begins = seconds
            return true
        }

        func pause() { asked.append("pause") }

        func goOn() -> Bool {
            asked.append("goOn")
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

        func stop() -> Bool {
            asked.append("stop")
            return true
        }
    }

    private let microphone = Microphone()

    override func tearDown() async throws {
        Metronome.shared.stop()
    }

    /// 2/4 from its start, at 120 beats a minute or the metronome's: a count of two seconds.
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

    func testTheMicrophoneBeginsHalfASecondBeforeTheFirstNote() async throws {
        let run = counted()
        let refused = await run.start()
        XCTAssertNil(refused)
        XCTAssertEqual(run.stage, .counting)
        XCTAssertFalse(run.taking, "nothing is recorded while it counts")
        await until { self.microphone.begins != nil }
        let begins = try XCTUnwrap(microphone.begins)
        XCTAssertLessThanOrEqual(begins, 0.3, "asked for shortly before its moment")
        await until { run.taking }
        XCTAssertTrue(run.taking)
        XCTAssertNil(run.beats.shown)
        XCTAssertNil(run.click, "no metronome clicked")
        _ = run.finish()
    }

    /// One take whatever pauses there were; its time stands with it.
    func testATakeStandsAndGoesOnAsOne() async throws {
        let run = TakeRun(recorder: microphone)
        _ = await run.start()
        guard case .recording = run.stage else { return XCTFail("no count: at once") }
        run.pause()
        guard case .paused(let at) = run.stage else { return XCTFail("it stands") }
        XCTAssertTrue(run.taking)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(run.stage, .paused(at: at), "the time does not go")
        XCTAssertTrue(run.goOn())
        guard case .recording(let since) = run.stage else { return XCTFail("it goes on") }
        XCTAssertEqual(Date().timeIntervalSince(since), at, accuracy: 0.1, "from where it stood")
        XCTAssertTrue(run.finish())
        XCTAssertEqual(microphone.asked, ["pause", "goOn", "stop"])
        XCTAssertEqual(run.stage, .none)
    }

    /// A call: what was played is kept as a take that stands, and what is not begun goes.
    func testAMicrophoneTakenAwayLeavesTheTakeStanding() async {
        let run = TakeRun(recorder: microphone)
        _ = await run.start()
        microphone.lost()
        guard case .paused = run.stage else { return XCTFail("it stands") }
        XCTAssertTrue(run.finish(), "«Стоп» keeps it")
        let next = counted()
        _ = await next.start()
        microphone.lost()
        XCTAssertEqual(next.stage, .none)
        XCTAssertFalse(microphone.ready)
    }

    /// «Играть со звуком»: the notes are asked for once, as the first note is due, and the take is on with them.
    func testTheNotesComeInWithTheFirstNote() async {
        let run = counted()
        var entered = 0
        run.enters = {
            entered += 1
            XCTAssertTrue(run.entered)
        }
        _ = await run.start()
        XCTAssertFalse(run.entered)
        await until { run.taking }
        try? await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(entered, 1)
        _ = run.finish()
    }

    func testACountCancelledRecordsNothing() async {
        let run = counted()
        _ = await run.start()
        run.cancel()
        XCTAssertEqual(run.stage, .none)
        XCTAssertFalse(microphone.ready, "the microphone is let go")
        try? await Task.sleep(for: .milliseconds(2200))
        XCTAssertEqual(run.stage, .none, "and nothing begins where the count would have ended")
    }

    func testTheAppGoneToTheBackgroundLetsTheCountGo() async {
        let run = counted()
        _ = await run.start()
        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        await until { run.stage == .none }
        XCTAssertEqual(run.stage, .none)
        XCTAssertFalse(microphone.ready)
    }

    /// The metronome stops too, and the count does not begin again on a clock of its own from the speaker.
    func testTheHeadphonesGoneLetTheMetronomesCountGoToo() async {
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

    func testACountThatStandsStillIsNotWaitedForForever() throws {
        let timeline = PlaybackTimeline(tempos: [.init(at: 0, microsecondsPerQuarter: 500_000)], beats: [],
                                        bars: [.init(start: 0, beatTicks: 480, beatsPerBar: 2, origin: 0, countTicks: 480)], end: 1920)
        let first = try XCTUnwrap(timeline.count(to: 0, rate: 1, beatsPerMinute: nil))
        let later = CountInReport(count: first.count, left: first.left - 480, ticksPerSecond: first.ticksPerSecond)
        XCTAssertFalse(TakeRun.stands(first, at: later, after: 0.6), "a moment behind: its engine began")
        XCTAssertFalse(TakeRun.stands(first, at: later, after: 1.4), "started again after another output came")
        XCTAssertTrue(TakeRun.stands(first, at: later, after: 1.6), "its engine did not start again")
    }
}
