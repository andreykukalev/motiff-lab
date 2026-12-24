import XCTest
@testable import MotiffLab

/// «Звук из видео» as its session holds it (2.0 stage 2; brief 4.1.13; canvas B-152; `VideoSoundSession`): the whole
/// sound is the stretch until the musician marks one, an edge is moved by a drag or put where the sound is by a
/// button, «Взять всё» brings the whole back, the times under the wave keep apart, and the stretch alone is written.
@MainActor
final class VideoSoundSessionTests: XCTestCase {
    private func ready() async throws -> VideoSoundSession {
        let session = VideoSoundSession(video: try intakeVideo(), origin: .file)
        addTeardownBlock { await MainActor.run { session.close() } }
        await session.appeared()
        let state = session.state
        XCTAssertEqual(state, .ready)
        return session
    }

    func off_testTheWholeSoundIsTakenUntilAStretchIsMarked() async throws {
        let session = try await ready()
        let length = session.length
        XCTAssertEqual(Double(length), 3_000, accuracy: 100)
        XCTAssertEqual(session.chosen, 0..<length)
        XCTAssertTrue(session.isWhole)
        XCTAssertNotNil(session.wave, "its wave is read")

        session.moveEdge(.start, to: 1_000)
        session.moveEdge(.end, to: 2_000)
        XCTAssertEqual(session.chosen, 1_000..<2_000)
        XCTAssertFalse(session.isWhole)
        XCTAssertEqual(PolkaVideoSoundControls.stretch(session.chosen, UIText(language: "ru")), "0:01,0–0:02,0 · 1,0 с",
                       "to the tenth, as a recording's segments")
        session.moveEdge(.end, to: 0)
        XCTAssertEqual(session.chosen, 1_000..<(1_000 + RecordingSegment.least), "an edge stops short of the other")
        session.moveEdge(.end, to: 90_000)
        XCTAssertEqual(session.chosen.upperBound, length, "and at the video's end")

        session.takeAll()
        XCTAssertTrue(session.isWhole)
    }

    func off_testAnEdgeIsPutWhereTheSoundIsWithoutADrag() async throws {
        let session = try await ready()
        let length = session.length
        session.place(at: 1_200)
        session.markEdge(.start)
        XCTAssertEqual(session.chosen, 1_200..<length)
        session.place(at: 2_400)
        session.markEdge(.end)
        XCTAssertEqual(session.chosen, 1_200..<2_400)
        // An end put before the start begins the stretch anew from the video's start.
        session.place(at: 500)
        session.markEdge(.end)
        XCTAssertEqual(session.chosen, 0..<500)
        session.place(at: 2_000)
        session.markEdge(.start)
        XCTAssertEqual(session.chosen, 2_000..<length, "a start put past the end takes the rest")
    }

    func off_testOnlyTheStretchIsWritten() async throws {
        let session = try await ready()
        session.moveEdge(.start, to: 1_000)
        session.moveEdge(.end, to: 2_000)
        let sound = try await session.take(named: "From a video").get()
        addTeardownBlock { try? FileManager.default.removeItem(at: sound.deletingLastPathComponent()) }
        let length = try XCTUnwrap(OriginalSounds.milliseconds(of: sound))
        XCTAssertEqual(Double(length), 1_000, accuracy: 150)
    }

    func off_testAVideoWithoutSoundIsRefusedInWords() async throws {
        let session = VideoSoundSession(video: try intakeVideo(sound: false), origin: .file)
        await session.appeared()
        let state = session.state
        XCTAssertEqual(state, .refused(.noSound))
        let taken = await session.take(named: "Nothing")
        XCTAssertEqual(taken, .failure(.unreadable), "nothing is written of it")
        session.close()
    }

    func off_testACopyTheSystemMadeGoesWithTheDialogAndTheMusiciansFileStays() throws {
        let copy = try intakeVideo()
        let session = VideoSoundSession(video: copy, origin: .photos, temporary: copy.deletingLastPathComponent())
        session.close()
        XCTAssertFalse(FileManager.default.fileExists(atPath: copy.path))
        let own = try intakeVideo()
        VideoSoundSession(video: own, origin: .file).close()
        XCTAssertTrue(FileManager.default.fileExists(atPath: own.path))
    }

    func off_testTheVideosDayIsWrittenInTheInterfacesLanguage() {
        XCTAssertEqual(VideoSoundSession.day(Date(timeIntervalSince1970: 1_797_328_800), language: "ru").contains("декабря"), true)
    }

    /// A video's stretch is written as a recording's segment is, to the tenth of a second (answer 5 of 18.12); from a
    /// minute on its length is a time.
    func off_testAStretchIsWrittenToTheTenth() {
        let text = UIText(language: "ru")
        XCTAssertEqual(PolkaVideoSoundControls.stretch(12_430..<25_870, text), "0:12,4–0:25,8 · 13,4 с")
        XCTAssertEqual(PolkaVideoSoundControls.stretch(10_000..<75_400, text), "0:10,0–1:15,4 · 1:05,4")
    }
}
