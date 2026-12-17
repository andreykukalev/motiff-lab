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

    func testTheWholeSoundIsTakenUntilAStretchIsMarked() async throws {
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
        XCTAssertEqual(session.chosenSeconds, 1)
        session.moveEdge(.end, to: 0)
        XCTAssertEqual(session.chosen, 1_000..<(1_000 + RecordingSegment.least), "an edge stops short of the other")
        session.moveEdge(.end, to: 90_000)
        XCTAssertEqual(session.chosen.upperBound, length, "and at the video's end")

        session.takeAll()
        XCTAssertTrue(session.isWhole)
    }

    func testAnEdgeIsPutWhereTheSoundIsWithoutADrag() async throws {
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

    func testOnlyTheStretchIsWritten() async throws {
        let session = try await ready()
        session.moveEdge(.start, to: 1_000)
        session.moveEdge(.end, to: 2_000)
        let sound = try await session.take(named: "From a video").get()
        addTeardownBlock { try? FileManager.default.removeItem(at: sound.deletingLastPathComponent()) }
        let length = try XCTUnwrap(OriginalSounds.milliseconds(of: sound))
        XCTAssertEqual(Double(length), 1_000, accuracy: 150)
    }

    func testAVideoWithoutSoundIsRefusedInWords() async throws {
        let session = VideoSoundSession(video: try intakeVideo(sound: false), origin: .file)
        await session.appeared()
        let state = session.state
        XCTAssertEqual(state, .refused(.noSound))
        let taken = await session.take(named: "Nothing")
        XCTAssertEqual(taken, .failure(.unreadable), "nothing is written of it")
        session.close()
    }

    func testACopyTheSystemMadeGoesWithTheDialogAndTheMusiciansFileStays() throws {
        let copy = try intakeVideo()
        let session = VideoSoundSession(video: copy, origin: .photos, temporary: copy.deletingLastPathComponent())
        session.close()
        XCTAssertFalse(FileManager.default.fileExists(atPath: copy.path))
        let own = try intakeVideo()
        VideoSoundSession(video: own, origin: .file).close()
        XCTAssertTrue(FileManager.default.fileExists(atPath: own.path))
    }

    func testTheTimesUnderTheWaveKeepApartWhateverTheLength() {
        // B-152: 6:40 on 856 points is written every minute.
        XCTAssertEqual(VideoSoundSession.labels(length: 400_000, width: 856, gap: 100), [0, 60_000, 120_000, 180_000, 240_000, 300_000, 360_000])
        XCTAssertEqual(VideoSoundSession.labels(length: 3_000, width: 856, gap: 100), [0, 1_000, 2_000, 3_000])
        XCTAssertEqual(VideoSoundSession.labels(length: 7_200_000, width: 856, gap: 100).count, 5, "two hours: every half hour")
        XCTAssertEqual(VideoSoundSession.labels(length: 0, width: 856, gap: 100), [])
        XCTAssertEqual(VideoSoundSession.day(Date(timeIntervalSince1970: 1_797_328_800), language: "ru").contains("декабря"), true)
    }
}
