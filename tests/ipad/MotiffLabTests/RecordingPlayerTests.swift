import AVFoundation
import UIKit
import XCTest

@testable import MotiffLab

/// The recording's player (2.0 stage 2; brief 4.13.10 and 6.6, canvas B-145 to B-147) on a tone: Play and the place heard,
/// the segment set while it plays and going round, with a pause between laps, a touch before and after it, the speed, the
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

    /// E-recloop-10: the recording's end stops the sound back at the start, as the notes' end does.
    func testTheRecordingsEndStopsTheSoundBackAtTheStart() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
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

    /// B-145: «Отсюда» puts the start where the sound is and leaves the end open; «Досюда» puts the end, turns «Повтор»
    /// on, and the segment goes round from its start at once.
    func testFromHereAndUntilHereSetTheSegmentWhileItPlaysAndItGoesRound() async throws {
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
        let (closed, cycle, state, from) = (player.segment, player.cycle, player.state, player.heard)
        let end = try XCTUnwrap(closed?.end)
        XCTAssertEqual(closed?.start, start)
        XCTAssertGreaterThanOrEqual(end, start + 400)
        XCTAssertTrue(cycle, "«Повтор» is on")
        XCTAssertEqual(state, .playing)
        XCTAssertEqual(from, start, accuracy: 1, "round from its start at once")

        await until { player.laps >= 2 }
        let (laps, heard) = (player.laps, player.heard)
        XCTAssertGreaterThanOrEqual(laps, 2, "it goes round until it is stopped")
        XCTAssertTrue((start..<end).contains(heard), "inside the segment (\(heard))")

        player.apply(.cycle)
        let off = player.cycle
        XCTAssertFalse(off)
        await until { player.heard > end || player.state == .stopped }
        let past = player.heard
        XCTAssertTrue(past > end || past == 0, "with «Повтор» off the sound plays on past the segment (\(past))")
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
        XCTAssertTrue(cycle)
        await until { player.state == .stopped }
        let (ended, back, laps, halt) = (player.state, player.heard, player.laps, player.halt)
        XCTAssertEqual(ended, .stopped, "it stops at the stretch's end")
        XCTAssertEqual(back, 500, accuracy: 1, "back at its start")
        XCTAssertEqual(laps, 0, "no lap went round")
        XCTAssertEqual(halt, .ended)
        try await Task.sleep(for: .milliseconds(400))
        let still = player.state
        XCTAssertEqual(still, .stopped, "nothing goes round later")

        player.apply(.press)
        await until { player.laps >= 1 }
        let round = player.laps
        XCTAssertGreaterThanOrEqual(round, 1, "Play after it: the segment goes round as any")
    }

    /// E-recloop-5: «Досюда» pressed while the sound stands sets the segment and «Повтор» and starts nothing; Play then
    /// starts at the segment's start.
    func testUntilHerePressedWhilePausedWaitsForPlayAtTheSegmentsStart() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.apply(.place(400))
        player.markStart()
        player.apply(.place(900))
        player.markEnd()
        let (segment, state, cycle) = (player.segment, player.state, player.cycle)
        XCTAssertEqual(segment, RecordingSegment(start: 400, end: 900))
        XCTAssertEqual(state, .stopped, "nothing starts by itself")
        XCTAssertTrue(cycle)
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
        XCTAssertTrue(kept, "«Повтор» is kept for the next segment")
        XCTAssertEqual(playing, .playing, "the sound plays on")
    }

    /// Brief 6.8.4, rule 4: a touch before a looping segment leads into the loop; one after it plays on while the loop
    /// waits, and the recording's end then puts the sound back at the segment's start.
    func testATouchBeforeTheSegmentLeadsIntoItAndOneAfterItPlaysOn() async throws {
        let player = try await loaded()
        defer { player.shutdown() }
        player.draw(1_000, 600)
        player.apply(.press)
        let from = player.heard
        XCTAssertEqual(from, 600, accuracy: 1, "Play starts the segment drawn, in either direction")

        player.apply(.place(200))
        let (leading, before, cycle) = (player.leadIn, player.heard, player.cycle)
        XCTAssertTrue(leading)
        XCTAssertTrue(cycle, "«Повтор» stays on")
        XCTAssertEqual(before, 200, accuracy: 1)
        await until { player.heard >= 600 }
        let entered = player.model.leadIn
        XCTAssertFalse(entered, "the lead-in ends in the segment")
        await until { player.laps >= 1 }
        let (laps, inside) = (player.laps, player.heard)
        XCTAssertGreaterThanOrEqual(laps, 1, "and the segment goes round")
        XCTAssertTrue((600..<1_000).contains(inside), "inside it (\(inside))")

        player.apply(.place(1_600))
        let (waiting, after) = (player.leadIn, player.heard)
        XCTAssertTrue(waiting, "after the segment the loop waits")
        XCTAssertEqual(after, 1_600, accuracy: 1)
        await until { player.state == .stopped }
        let (ended, back, over) = (player.state, player.heard, player.leadIn)
        XCTAssertEqual(ended, .stopped, "it played on to the recording's end")
        XCTAssertEqual(back, 600, accuracy: 1, "back at the segment's start")
        XCTAssertFalse(over)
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
        player.shaping.semitones = 40
        player.shaping.cents = -80
        player.shaping.tone = RecordingTone(300)
        player.lapPause = 9_000
        let (percent, semitones, cents, pause) = (player.tempo.percent, player.shaping.semitones, player.shaping.cents, player.lapPause)
        XCTAssertEqual(percent, RecordingSpeed.range.lowerBound)
        XCTAssertEqual(semitones, 12)
        XCTAssertEqual(cents, -50)
        XCTAssertEqual(pause, 3_000)
        XCTAssertEqual(player.shaping.tone.value, 100)
    }

    /// ZV-16, ZV-17: what is brought out in the sound and the bass an octave up change it while it plays, and it goes on.
    func testTheSoundGoesOnWhileItsBalanceAndBassChange() async throws {
        let player = try await loaded(4_000)
        defer { player.shutdown() }
        player.apply(.press)
        await until { player.heard > 100 }
        player.shaping.tone = RecordingTone(-60)
        player.shaping.bassUp = true
        let then = player.heard
        await until { player.heard > then + 200 }
        XCTAssertEqual(player.state, .playing)
        XCTAssertGreaterThan(player.heard, then + 200)
        player.shaping.bassUp = false
        player.apply(.press)
        XCTAssertEqual(player.state, .stopped)
    }

    /// The bass's unit is one the system makes and runs: without it the switch would change nothing.
    func testTheSystemMakesTheUnitOfTheBass() async {
        let node = await BassOctaveUnit.node()
        XCTAssertTrue(node?.auAudioUnit is BassOctaveUnit)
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
