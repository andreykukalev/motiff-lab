import XCTest

@testable import MotiffLab

/// The segment and «Цикл» of the recording's player (kit rules, «Цикл», «Запись: участок и закладки»; brief 4.13.10) on a tone: the
/// edges put while it plays and while it stands, going round or once, a touch in the segment and outside it, the pause between laps.
@MainActor
final class RecordingPlayerSegmentTests: RecordingPlayerTestCase {
    /// An edge put where the sound is, the end left open, then the end: the sound goes round the segment from its start. «Цикл» off is
    /// heard at the end of what plays: the segment to its end, once, and the cursor back at its start.
    func testTheEdgesPutWhileItPlaysGoRoundAndCycleOffStopsAtTheSegmentsEnd() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.apply(.press)
        await until { player.heard >= 300 }
        player.markStart()
        let open = player.segment
        let start = try XCTUnwrap(open?.start)
        XCTAssertGreaterThanOrEqual(start, 300)
        XCTAssertNil(open?.end, "its end is open")
        await until { player.heard >= start + 400 }
        player.markEnd()
        let (closed, state, from) = (player.segment, player.state, player.heard)
        let end = try XCTUnwrap(closed?.end)
        XCTAssertEqual(closed?.start, start)
        XCTAssertGreaterThanOrEqual(end, start + 400)
        XCTAssertEqual(state, .playing)
        XCTAssertEqual(from, start, accuracy: 1, "round from its start at once")

        await until { player.laps >= 2 }
        let (laps, heard) = (player.laps, player.heard)
        XCTAssertGreaterThanOrEqual(laps, 2, "it goes round until it is stopped")
        XCTAssertTrue((start..<end).contains(heard), "inside the segment (\(heard))")

        player.turnCycle(false)
        let (off, still) = (player.cycle, player.state)
        XCTAssertFalse(off)
        XCTAssertEqual(still, .playing, "a sound that plays is not cut off")
        await until { player.state == .stopped }
        let (over, back) = (player.state, player.heard)
        XCTAssertEqual(over, .stopped, "the lap played to its end")
        XCTAssertEqual(back, start, accuracy: 1, "the cursor at the segment's start")
    }

    /// Kit rules, «Цикл» (test 48): on by itself, it starts no sound, and no segment set turns it on; with no segment the whole
    /// recording goes round, and turned off in the pause between laps the sound stops there.
    func testCycleIsAStateThatStartsNothingAndTheWholeRecordingGoesRound() async throws {
        let player = try await loaded(600)
        defer { player.shutdown() }
        let first = player.cycle
        XCTAssertTrue(first, "on the first time")
        player.turnCycle(false)
        player.draw(100, 400)
        player.turnCycle(true)
        player.turnCycle(false)
        let (state, cycle) = (player.state, player.cycle)
        XCTAssertEqual(state, .stopped)
        XCTAssertFalse(cycle)

        player.hold(segment: nil)
        player.turnCycle(true)
        player.lapPause = 1_000
        player.apply(.press)
        await until { player.laps >= 1 }
        let (round, at) = (player.state, player.heard)
        XCTAssertEqual(round, .playing, "the whole recording goes round")
        XCTAssertEqual(at, 0)
        player.turnCycle(false)
        let (stopped, there) = (player.state, player.heard)
        XCTAssertEqual(stopped, .stopped, "off in the pause between laps")
        XCTAssertEqual(there, 0)
    }

    /// A draft's приём «Как на записи» (`ScoreController.hearTechnique`): the stretch is heard once from its start and
    /// stops back there, with no lap after it.
    func testAStretchPlayedOnceStopsAtItsEndBackAtItsStart() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.apply(.place(1_200))
        player.playOnce(RecordingSegment(start: 500, end: 800))
        let (playing, from, segment, cycle) = (player.state, player.heard, player.segment, player.cycle)
        XCTAssertEqual(playing, .playing)
        XCTAssertEqual(from, 500, accuracy: 1, "from the stretch's start, wherever the sound was")
        XCTAssertEqual(segment, RecordingSegment(start: 500, end: 800))
        XCTAssertFalse(cycle)
        await until { player.state == .stopped }
        let (ended, back, laps, halt) = (player.state, player.heard, player.laps, player.halt)
        XCTAssertEqual(ended, .stopped, "it stops at the stretch's end")
        XCTAssertEqual(back, 500, accuracy: 1, "back at its start")
        XCTAssertEqual(laps, 0, "no lap went round")
        XCTAssertEqual(halt, .ended)
        try await Task.sleep(for: .milliseconds(400))
        let still = player.state
        XCTAssertEqual(still, .stopped, "nothing goes round later")

        player.turnCycle(true)
        player.apply(.press)
        await until { player.laps >= 1 }
        let round = player.laps
        XCTAssertGreaterThanOrEqual(round, 1, "Play after it with «Цикл»: the segment goes round as any")
    }

    /// E-recloop-5: an end put while the sound stands sets the segment and starts nothing; Play then
    /// starts at the segment's start.
    func testUntilHerePressedWhilePausedWaitsForPlayAtTheSegmentsStart() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.apply(.place(400))
        player.markStart()
        player.apply(.place(900))
        player.markEnd()
        let (segment, state) = (player.segment, player.state)
        XCTAssertEqual(segment, RecordingSegment(start: 400, end: 900))
        XCTAssertEqual(state, .stopped, "nothing starts by itself")
        player.apply(.press)
        let from = player.heard
        XCTAssertEqual(from, 400, accuracy: 1)

        player.nudge(.start, later: true)
        player.nudge(.end, later: false)
        let nudged = player.segment
        XCTAssertEqual(nudged, RecordingSegment(start: 500, end: 800), "each edge a step")
        player.hold(segment: nil)
        let (cleared, kept, playing) = (player.segment, player.cycle, player.state)
        XCTAssertNil(cleared)
        XCTAssertTrue(kept, "«Цикл» stays as it was")
        XCTAssertEqual(playing, .playing, "the sound plays on")
    }

    /// E-recloop-5: an end put where a pause stopped the sound, which is at no whole millisecond, takes the cursor to the start too.
    func testUntilHereAfterAPauseGoesToTheSegmentsStart() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        for _ in 0..<6 {
            player.hold(segment: nil)
            player.apply(.place(400))
            player.markStart()
            player.apply(.press)
            await until { player.heard >= 520 }
            player.apply(.press)
            player.markEnd()
            let (state, heard) = (player.state, player.heard)
            XCTAssertEqual(state, .stopped)
            XCTAssertEqual(heard, 400, accuracy: 1)
        }
    }

    /// Paused as the segment's last sound is played out («Цикл» off): over, back at its start, so the next Play repeats it.
    func testAPauseAtTheVeryEndOfTheSegmentGoesBackToItsStart() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.turnCycle(false)
        player.tempo.percent = 25
        player.hold(segment: RecordingSegment(start: 400, end: 600))
        player.apply(.place(500))
        player.apply(.press)
        await until { player.heard >= 600 || player.state == .stopped }
        if player.state == .playing { player.apply(.press) }
        let (state, heard) = (player.state, player.heard)
        XCTAssertEqual(state, .stopped)
        XCTAssertEqual(heard, 400, accuracy: 1)
    }

    /// Kit rules, «Запись: участок и закладки» (test 49): a touch in the segment plays it from there and round; one outside plays the
    /// recording on, past the segment, and with «Цикл» on the whole recording goes round.
    func testATouchInTheSegmentGoesRoundItAndOneOutsidePlaysTheRecordingOn() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.draw(1_000, 600)
        player.apply(.press)
        let from = player.heard
        XCTAssertEqual(from, 600, accuracy: 1, "a segment drawn takes the cursor to its start, in either direction")

        player.apply(.place(300))
        await until { player.heard > 1_100 }
        let (past, none) = (player.heard, player.laps)
        XCTAssertGreaterThan(past, 1_100, "from before the segment through it and on")
        XCTAssertEqual(none, 0)
        player.apply(.place(1_700))
        await until { player.laps >= 1 }
        let (whole, segment) = (player.heard, player.segment)
        XCTAssertLessThan(whole, 600, "round the whole recording")
        XCTAssertEqual(segment, RecordingSegment(start: 600, end: 1_000), "the segment stays")

        player.apply(.place(800))
        let laps = player.laps
        await until { player.laps >= laps + 2 }
        let inside = player.heard
        XCTAssertTrue((600..<1_000).contains(inside), "round the segment (\(inside))")
    }

    /// B-147: with a pause between laps the sound waits at the segment's start, still playing, then goes round again.
    /// E-recloop-6 and 7: a touch in the pause plays from there at once, and Play pressed in it pauses.
    func testAPauseBetweenLapsWaitsAtTheSegmentsStart() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.lapPause = 400
        player.draw(500, 700)
        player.apply(.press)
        await until { player.laps == 1 }
        let (state, resting) = (player.state, player.heard)
        XCTAssertEqual(state, .playing, "the pause is part of the playing")
        XCTAssertEqual(resting, 500, accuracy: 1)
        await until { player.heard > 505 }
        let (resumed, playing) = (player.heard, player.state)
        XCTAssertTrue((505...700).contains(resumed), "then it goes round again (\(resumed))")
        XCTAssertEqual(playing, .playing)

        await until { player.laps == 2 }
        player.apply(.place(600))
        let (touched, still) = (player.heard, player.state)
        XCTAssertEqual(touched, 600, accuracy: 1)
        XCTAssertEqual(still, .playing, "a touch in the pause plays at once")
        // Waited for inside the pause itself: a poll that came after it would pause the next lap mid-way.
        await until { player.laps >= 3 && abs(player.heard - 500) <= 1 }
        player.apply(.press)
        let paused = player.state
        XCTAssertEqual(paused, .stopped)
        try await Task.sleep(for: .milliseconds(500))
        let (later, at) = (player.state, player.heard)
        XCTAssertEqual(later, .stopped, "paused in the pause, it stays paused")
        XCTAssertEqual(at, 500, accuracy: 1)
    }
}
