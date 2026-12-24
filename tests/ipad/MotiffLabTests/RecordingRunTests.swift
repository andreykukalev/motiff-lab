import XCTest

@testable import MotiffLab

/// What the recording's player node plays since its last start (`RecordingRun`, 2.0 stage 2): the frames it has played
/// give the place in the file and the laps, as the notes' engine goes round a loop, plays on past it and ends.
final class RecordingRunTests: XCTestCase {
    func off_testBeforeTheLoopsEndTheSoundPlaysToItAndGoesRound() {
        let run = RecordingRun(from: 1_000, loop: 2_000..<3_000, length: 10_000, seamless: true)
        XCTAssertEqual(run.first, 1_000..<3_000, "the lead-in and the first lap are one stretch")
        XCTAssertTrue(run.rounds)
        XCTAssertEqual(run.lap, 2_000..<3_000)
        XCTAssertTrue(run.place(after: 0) == (1_000, 0))
        XCTAssertTrue(run.place(after: 1_999) == (2_999, 0))
        XCTAssertTrue(run.place(after: 2_000) == (2_000, 1), "the loop's end is its start, one lap gone")
        XCTAssertTrue(run.place(after: 4_500) == (2_500, 3))
        XCTAssertTrue(run.place(after: -9) == (1_000, 0), "nothing heard yet")
    }

    func off_testWithAPauseBetweenLapsOnlyTheLapSoundingIsScheduled() {
        let run = RecordingRun(from: 2_500, loop: 2_000..<3_000, length: 10_000, seamless: false)
        XCTAssertEqual(run.first, 2_500..<3_000)
        XCTAssertTrue(run.rounds, "its end is a lap's end")
        XCTAssertNil(run.lap)
        XCTAssertTrue(run.place(after: 900) == (3_000, 0), "past it, the place waits at its end until the player says the lap ended")
        XCTAssertEqual(run.lapsQueued(ahead: 99_999), 0)
    }

    func off_testPastTheLoopsEndTheSoundPlaysOnToTheFilesEnd() {
        let run = RecordingRun(from: 3_000, loop: 2_000..<3_000, length: 10_000, seamless: true)
        XCTAssertEqual(run.first, 3_000..<10_000)
        XCTAssertFalse(run.rounds, "the loop waits")
        XCTAssertNil(run.lap)
        XCTAssertEqual(RecordingRun(from: 0, loop: nil, length: 10_000, seamless: true).first, 0..<10_000)
    }

    func off_testALoopAndAPlaceAreHeldWithinTheFile() {
        let wide = RecordingRun(from: -7, loop: -50..<99_999, length: 10_000, seamless: true)
        XCTAssertEqual(wide.first, 0..<10_000)
        XCTAssertEqual(wide.lap, 0..<10_000)
        XCTAssertTrue(RecordingRun(from: 12_000, loop: nil, length: 10_000, seamless: true).first.isEmpty, "at the end nothing is left to play")
        XCTAssertFalse(RecordingRun(from: 0, loop: 5..<5, length: 10, seamless: true).rounds, "an empty loop is none")
        XCTAssertTrue(RecordingRun(from: 0, loop: 0..<5, length: 0, seamless: true).first.isEmpty, "an empty file")
    }

    /// A short loop is queued many laps ahead, so its next lap never comes late; a long one, two.
    func off_testEnoughLapsAreQueuedAheadForAShortLoop() {
        let short = RecordingRun(from: 0, loop: 0..<4_410, length: 441_000, seamless: true)
        XCTAssertEqual(short.lapsQueued(ahead: 132_300), 30)
        XCTAssertEqual(RecordingRun(from: 0, loop: 0..<441_000, length: 441_000, seamless: true).lapsQueued(ahead: 132_300), 2)
    }

    /// The place heard is the node's count moved on from its last render and held back by the latency (as `Player.heard`).
    func off_testTheFramesHeardMoveOnFromTheLastRenderLessTheLatency() {
        XCTAssertEqual(RecordingRun.heard(played: 44_100, since: 0.1, latency: 0.05, held: 0, perSecond: 22_050), 44_100 + 1_102, "at half speed")
        XCTAssertEqual(
            RecordingRun.heard(played: 44_100, since: 10, latency: 0, held: 0, perSecond: 44_100), 44_100 + Int64(Player.heardAhead * 44_100),
            "a render long ago means the audio stopped: the place waits near it"
        )
        XCTAssertEqual(RecordingRun.heard(played: 100, since: 0, latency: 0.5, held: 0, perSecond: 44_100), 0, "never before the run's start")
    }

    /// E-recloop-12 (Andrei, 18.12: quiet tails cut off, more at 70 % than at 100 %): what the stretch unit holds is
    /// frames of the file not heard yet, as many at any speed; the node's count less them is what was heard.
    func off_testTheFramesTheStretchUnitHoldsAreNotHeardYetAtAnySpeed() {
        for perSecond in [11_025.0, 30_870, 44_100, 66_150] {
            XCTAssertEqual(
                RecordingRun.heard(played: 44_100, since: 0, latency: 0, held: 4_096, perSecond: perSecond), 44_100 - 4_096,
                "at \(perSecond / 441) %"
            )
        }
        XCTAssertEqual(RecordingRun.heard(played: 1_000, since: 0, latency: 0, held: 4_096, perSecond: 44_100), 0, "never before the run's start")
    }

    /// E-recloop-12 at the speeds' ends: the time since the last render moves the place on at the speed, the latency after
    /// the stretch unit (the call site's `outputPresentationLatency − unit.latency`) holds it back at the speed too, and
    /// what the unit holds is taken off as frames of the file, the same at a quarter and at 150 %.
    func off_testTheTimeSinceTheRenderAndTheLatencyCountAtTheSpeedAt25And150Percent() {
        let rate = 44_100.0
        for (speed, moved) in [(0.25, Int64(551)), (1.5, Int64(3_307))] {
            XCTAssertEqual(
                RecordingRun.heard(played: 44_100, since: 0.1, latency: 0.05, held: 4_096, perSecond: rate * speed), 44_100 + moved - 4_096,
                "at \(speed): 50 ms of the listener's time is \(moved) frames of the file"
            )
        }
        XCTAssertEqual(
            RecordingRun.heard(played: 44_100, since: 0.05, latency: 0.1, held: 4_096, perSecond: rate * 0.25), 44_100 - 552 - 4_096,
            "a latency longer than the time since the render holds the place back, at the speed (551.25 frames, down)"
        )
        XCTAssertEqual(
            RecordingRun.heard(played: 44_100, since: 0.1, latency: -0.2, held: 0, perSecond: rate * 1.5), 44_100 + 6_615,
            "a unit whose latency outweighs the output's (a negative difference) holds nothing back"
        )
    }

    /// E-recloop-12: behind a run's last stretch the node plays silence as long as the stretch unit holds, at least a
    /// tenth of a second of the file, so the unit lets the stretch's last frame out before its end is told.
    func off_testTheSilenceBehindTheLastStretchIsAtLeastWhatTheStretchUnitHolds() {
        XCTAssertEqual(RecordingRun.flush(held: 8_192, rate: 44_100), 8_192)
        XCTAssertEqual(RecordingRun.flush(held: 0, rate: 44_100), 4_410, "a unit that tells no latency")
        XCTAssertEqual(RecordingRun.flush(held: 100, rate: 48_000), 4_800)
    }

    /// E-recloop-12: the pause between laps counts from the lap's last frame heard, in the listener's time, at any speed:
    /// the silence behind the lap went through the stretch unit at the speed, and its end was told when what the unit
    /// holds would be out at the recording's own speed.
    func off_testThePauseBetweenLapsCountsFromTheLastFrameHeard() {
        for speed in [0.25, 0.7, 1, 1.5] {
            XCTAssertEqual(RecordingRun.wait(500, flush: 4_410, held: 4_410, rate: 44_100, speed: speed), 400, "at \(speed): 100 ms were heard before")
        }
        XCTAssertEqual(RecordingRun.wait(1_000, flush: 4_410, held: 0, rate: 44_100, speed: 0.25), 600, "a tenth of the file is 400 ms at a quarter")
        XCTAssertEqual(RecordingRun.wait(1_000, flush: 4_410, held: 0, rate: 44_100, speed: 1), 900)
        XCTAssertEqual(RecordingRun.wait(200, flush: 4_410, held: 0, rate: 44_100, speed: 0.25), 0, "a pause shorter than the silence: the next lap at once")
        XCTAssertEqual(RecordingRun.wait(300, flush: 4_410, held: 0, rate: 0, speed: 1), 300, "a recording not loaded yet")
    }

    func off_testALapStoppedWhileItsSilencePlaysOutGoesOnAtTheLoopsStart() {
        let lapped = RecordingRun(from: 1_000, loop: 1_000..<3_000, length: 10_000, seamless: false)
        let played = lapped.place(after: 5_000)
        XCTAssertEqual(played.frame, 3_000, "past the lap's end the place waits at it while the silence plays")
        let on = lapped.goesOn(from: played, loop: 1_000..<3_000)
        XCTAssertEqual(on.frame, 1_000, "the loop's start, never on to the file's end")
        XCTAssertEqual(on.laps, 1)
        let inside = lapped.place(after: 500)
        XCTAssertEqual(lapped.goesOn(from: inside, loop: 1_000..<3_000).frame, 1_500, "inside the lap the place stays")
        let once = RecordingRun(from: 1_000, loop: nil, length: 10_000, seamless: false)
        XCTAssertEqual(once.goesOn(from: once.place(after: 20_000), loop: nil).frame, 10_000, "no loop: the file's end")
    }

    func off_testFramesAndWholeMilliseconds() {
        XCTAssertEqual(RecordingRun.frame(at: 1_500, rate: 44_100), 66_150)
        XCTAssertEqual(RecordingRun.milliseconds(at: 66_150, rate: 44_100), 1_500)
        XCTAssertEqual(RecordingRun.milliseconds(at: 5, rate: 0), 0, "a recording not loaded yet")
    }
}
