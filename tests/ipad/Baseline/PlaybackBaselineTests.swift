import AVFoundation
import UIKit
import XCTest

@testable import MotiffLab

/// PLAY-07 (docs/ux-baseline.md; answers 17 and 19 of 1.4, built in 1.4 by a-1, #812; answers 29 and 30, built in 1.5 by
/// a-2, #823): what the player hears pauses when the app goes to the background (the screen locked too) or the headphones
/// go, and stays paused when the player comes back: the piece's notes with the metronome clicking with them, the music
/// of the Reference sheet opened by «Круг» (its chords, scales and progressions), the metronome on its own and a
/// recording in its own player. Taken through the players the screens own, with the
/// system's notifications posted as iOS posts them; the sound itself is the device's.
@MainActor
final class PlaybackBaselineTests: XCTestCase {
    private var opened: [Int32] = []

    override func tearDown() async throws {
        Metronome.shared.stop()
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
    }

    /// The app gone to the background, as iOS tells it also when the screen locks.
    private func appGoesAway() async {
        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        await Task.yield()
    }

    /// The audio route changed for `reason`: `.oldDeviceUnavailable` is the headphones gone.
    private func route(_ reason: AVAudioSession.RouteChangeReason) async {
        let info = [AVAudioSessionRouteChangeReasonKey: reason.rawValue]
        NotificationCenter.default.post(name: AVAudioSession.routeChangeNotification, object: nil, userInfo: info)
        await Task.yield()
    }

    func off_testPLAY07TheNotesTheirMetronomeAndTheReferencesMusicPauseInTheBackgroundAndWithTheHeadphonesGone() async throws {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        opened.append(piece.id)
        let player = Player()
        defer { player.shutdown() }
        await player.load(piece: piece.id)
        let ready = player.ready
        XCTAssertTrue(ready, "the piece's sound loaded")
        player.toggle()
        await until { player.state == .playing && player.tick > 480 }
        let metronome = Metronome.shared
        metronome.start()
        let started = metronome.running
        XCTAssertTrue(started, "the metronome clicks with the piece")

        await route(.newDeviceAvailable)
        let pluggedIn = player.state
        XCTAssertEqual(pluggedIn, .playing, "headphones plugged in: it plays on")
        await route(.oldDeviceUnavailable)
        let unplugged = player.state
        let clicking = metronome.running
        XCTAssertEqual(unplugged, .stopped, "the headphones gone: paused, nothing goes on from the speaker")
        XCTAssertFalse(clicking, "the metronome clicking with the piece stops with it")
        player.toggle()
        await until { player.state == .playing }
        let again = player.state
        XCTAssertEqual(again, .playing, "Play plays on")
        await appGoesAway()
        let away = player.state
        XCTAssertEqual(away, .stopped, "the app gone to the background: paused at once")
        try await Task.sleep(for: .milliseconds(300))
        let back = player.state
        XCTAssertEqual(back, .stopped, "still paused when the player comes back")

        let answer = await PieceCore(piece: piece.id).playback()
        let score = try XCTUnwrap(answer.value.map(PlaybackScore.init), answer.message ?? "the piece's playback score")
        let reference = ReferenceController()
        defer { reference.stop() }
        await reference.listen("chords", score, loop: true)
        let sounding = reference.playing
        XCTAssertEqual(sounding, "chords")
        await appGoesAway()
        let stopped = reference.playing
        XCTAssertNil(stopped, "the Reference sheet's chords stop too, their Play shown again")
    }

    func off_testPLAY07TheMetronomeOnItsOwnAndARecordingStopInTheBackgroundAndWithTheHeadphonesGone() async throws {
        let metronome = Metronome()
        defer { metronome.stop() }
        metronome.start()
        let clicking = metronome.running
        XCTAssertTrue(clicking, "the metronome on its own clicks")
        await route(.oldDeviceUnavailable)
        let unplugged = metronome.running
        XCTAssertFalse(unplugged, "the metronome on its own: stopped with the headphones gone")
        metronome.start()
        let again = metronome.running
        XCTAssertTrue(again, "its button starts it again")
        await appGoesAway()
        let away = metronome.running
        XCTAssertFalse(away, "and in the background")

        // The recording's own player since 2.0 (the recording's screen, a draft's «Как на записи»).
        let recording = RecordingPlayer()
        defer { recording.shutdown() }
        await recording.load(try silence())
        recording.apply(.press)
        let heard = recording.state
        XCTAssertEqual(heard, .playing, "the recording plays in its own player")
        await route(.oldDeviceUnavailable)
        let paused = recording.state
        XCTAssertEqual(paused, .stopped, "the headphones gone: the recording pauses")
        recording.apply(.press)
        await until { recording.heard > 300 }
        let playing = recording.state
        XCTAssertEqual(playing, .playing, "it plays on")
        await appGoesAway()
        let (inBackground, at, why) = (recording.state, recording.heard, recording.halt)
        XCTAssertEqual(inBackground, .stopped, "the app gone to the background: paused")
        XCTAssertGreaterThan(at, 300, "where it was heard")
        XCTAssertEqual(why, .interrupted, "and the screen says why")
        try await Task.sleep(for: .milliseconds(150))
        let (still, waited) = (recording.state, recording.heard)
        XCTAssertEqual(still, .stopped, "it stays paused when the player comes back")
        XCTAssertEqual(waited, at, "its time shows where it paused")
    }
}
