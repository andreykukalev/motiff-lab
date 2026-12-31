import AVFoundation
import UIKit
import XCTest

@testable import MotiffLab

/// The recording's player (2.0 stage 2; brief 4.13.10 and 6.6, canvas B-145 to B-147) on a tone: Play and the place heard,
/// the speed, the recording's end and what the system does to the iPad's audio; its segment: RecordingPlayerSegmentTests. Under the
/// tests it is silent (`EngineKeeper.silent`).
@MainActor
final class RecordingPlayerTests: RecordingPlayerTestCase {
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
