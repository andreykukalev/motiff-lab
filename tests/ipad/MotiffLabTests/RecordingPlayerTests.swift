import AVFoundation
import UIKit
import XCTest

@testable import MotiffLab

/// The recording's player (2.0 stage 2; brief 4.13.10 and 6.6, canvas B-145 to B-147) on a tone: Play and the place heard,
/// the segment set while it plays, «Цикл» on and off, the pause between laps, a touch before and after the segment, the speed, the
/// recording's end and what the system does to the iPad's audio. Under the tests it is silent (`EngineKeeper.silent`).
@MainActor
final class RecordingPlayerTests: XCTestCase {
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
    private func loaded(_ milliseconds: Int = 2_000) async throws -> RecordingPlayer {
        let player = RecordingPlayer()
        await player.load(try tone(milliseconds))
        let ready = player.ready
        let failure = player.failure
        XCTAssertTrue(ready, "the recording loaded (failure: \(String(describing: failure)))")
        return player
    }

    func testARecordingLoadsWithItsLengthAndAFileThatCannotBeReadSaysSo() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        let (length, heard, state) = (player.length, player.heard, player.state)
        XCTAssertEqual(length, 2_000, "in whole milliseconds")
        XCTAssertEqual(heard, 0)
        XCTAssertEqual(state, .stopped)

        let nothing = FileManager.default.temporaryDirectory.appendingPathComponent("player-\(UUID().uuidString).wav")
        try Data([1, 2, 3]).write(to: nothing)
        defer { try? FileManager.default.removeItem(at: nothing) }
        let broken = RecordingPlayer()
        await broken.load(nothing)
        broken.apply(.press)
        broken.draw(100, 500)
        let (failure, ready, playing, segment) = (broken.failure, broken.ready, broken.state, broken.segment)
        XCTAssertEqual(failure, .unreadable, "a typed failure the interface words")
        XCTAssertFalse(ready)
        XCTAssertEqual(playing, .stopped, "Play does nothing without a sound")
        XCTAssertNil(segment, "nor is a segment set")
    }

    func testPlayAnswersAtOnceAndThePlaceIsHeardWhereTheSoundIs() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.apply(.press)
        let atOnce = player.state
        XCTAssertEqual(atOnce, .playing, "Play shows at once")
        await until { player.heard > 200 }
        let moved = player.heard
        XCTAssertGreaterThan(moved, 200, "the place moves with the sound")

        player.apply(.press)
        let (paused, at) = (player.state, player.heard)
        XCTAssertEqual(paused, .stopped)
        try await Task.sleep(for: .milliseconds(150))
        let waited = player.heard
        XCTAssertEqual(waited, at, "paused, the place waits")
        player.apply(.press)
        let (again, from) = (player.state, player.heard)
        XCTAssertEqual(again, .playing)
        XCTAssertEqual(from, at, accuracy: 1, "Play goes on from there")

        player.apply(.place(1_500))
        let (playing, touched) = (player.state, player.heard)
        XCTAssertEqual(playing, .playing, "a touch moves the sound and it plays on")
        XCTAssertEqual(touched, 1_500, accuracy: 1)
    }

    /// E-recloop-10: with «Цикл» off the recording's end stops the sound back at the start, as the notes' end does.
    func testTheRecordingsEndStopsTheSoundBackAtTheStart() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.turnCycle(false)
        player.apply(.place(1_700))
        player.apply(.press)
        await until { player.state == .stopped }
        let (ended, back) = (player.state, player.heard)
        XCTAssertEqual(ended, .stopped)
        XCTAssertEqual(back, 0)

        player.apply(.place(-5))
        let first = player.heard
        XCTAssertEqual(first, 0, "a touch is kept within the recording: never before its start")
        player.apply(.place(99_999))
        let last = player.heard
        XCTAssertEqual(last, 2_000, "nor past its end")
        player.apply(.press)
        let (over, from) = (player.state, player.heard)
        XCTAssertEqual(over, .playing, "Play at the end starts over")
        XCTAssertEqual(from, 0)
    }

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

    /// Brief 4.13.10: the speed goes from 25 % to 150 % as the notes' does; B-147 and Andrei's answer 2 of 16 December:
    /// semitones within an octave, cents within half a semitone, a pause of up to 3 s.
    func testTheSpeedSlowsTheSoundAndTheSettingsKeepWithinTheirRanges() async throws {
        let player = try await loaded(4_000)
        defer { player.shutdown() }
        player.tempo.percent = 50
        player.apply(.press)
        try await Task.sleep(for: .milliseconds(1_000))
        let (half, state) = (player.heard, player.state)
        XCTAssertTrue((250...750).contains(half), "half the speed: about half a second of sound in a second (\(half))")
        player.tempo.percent = 150
        let changed = player.state
        XCTAssertEqual(state, .playing)
        XCTAssertEqual(changed, .playing, "E-recloop-8: a change of speed goes on from where the sound is")

        player.tempo.percent = 10
        player.semitones = 40
        player.cents = -80
        player.lapPause = 9_000
        let (percent, semitones, cents, pause) = (player.tempo.percent, player.semitones, player.cents, player.lapPause)
        XCTAssertEqual(percent, RecordingSpeed.range.lowerBound)
        XCTAssertEqual(semitones, 12)
        XCTAssertEqual(cents, -50)
        XCTAssertEqual(pause, 3_000)
    }

    /// The recording's screen says why the sound stopped by itself (the end heard, a call or the headphones gone), and
    /// no longer once the musician acts on the sound; a pause of the musician's own has no reason.
    func testASoundThatStoppedByItselfSaysWhyUntilTheMusicianActs() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.apply(.press)
        await until { player.heard > 100 }
        player.apply(.press)
        let own = player.halt
        XCTAssertNil(own, "paused by the musician")
        player.turnCycle(false)

        player.apply(.place(1_700))
        player.apply(.press)
        await until { player.state == .stopped }
        let ended = player.halt
        XCTAssertEqual(ended, .ended)
        player.apply(.press)
        let again = player.halt
        XCTAssertNil(again, "Play at the end starts over")

        await until { player.heard > 100 }
        await system(AVAudioSession.interruptionNotification, [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue])
        let interrupted = player.halt
        XCTAssertEqual(interrupted, .interrupted)
        player.apply(.place(500))
        let touched = player.halt
        XCTAssertNil(touched, "a touch of the wave")
    }

    private func system(_ name: Notification.Name, _ info: [AnyHashable: Any]? = nil) async {
        NotificationCenter.default.post(name: name, object: nil, userInfo: info)
        // The keeper hears it on the main queue, posted from it: at once.
        await Task.yield()
    }

    /// Brief 6.6: a call, the app gone to the background and the headphones gone pause the sound where it is, and it
    /// plays on only from Play.
    func testACallTheBackgroundAndTheHeadphonesGonePauseTheSound() async throws {
        let player = try await loaded(4_000)
        defer { player.shutdown() }
        let pauses: [(Notification.Name, [AnyHashable: Any]?)] = [
            (AVAudioSession.interruptionNotification, [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue]),
            (UIApplication.didEnterBackgroundNotification, nil),
            (AVAudioSession.routeChangeNotification, [AVAudioSessionRouteChangeReasonKey: AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue]),
        ]
        for (name, info) in pauses {
            let before = player.heard
            player.apply(.press)
            await until { player.heard > before + 100 }
            await system(name, info)
            let (state, at) = (player.state, player.heard)
            XCTAssertEqual(state, .stopped, "\(name.rawValue): paused at once")
            XCTAssertGreaterThan(at, before + 100, "where it was heard")
            try await Task.sleep(for: .milliseconds(150))
            let (later, waited) = (player.state, player.heard)
            XCTAssertEqual(later, .stopped, "\(name.rawValue): still paused")
            XCTAssertEqual(waited, at)
        }
        player.apply(.press)
        await system(AVAudioSession.routeChangeNotification, [AVAudioSessionRouteChangeReasonKey: AVAudioSession.RouteChangeReason.newDeviceAvailable.rawValue])
        let plugged = player.state
        XCTAssertEqual(plugged, .playing, "an output added: the sound plays on")
    }
}
