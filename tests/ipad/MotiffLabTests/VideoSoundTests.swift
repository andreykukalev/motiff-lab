import AVFoundation
import XCTest
@testable import MotiffLab

/// The sound of a video (2.0 stage 2; brief 4.1.13, 7.21; canvas B-152; Andrei's answer 4; `VideoSound`) on a tiny
/// video bundled with the tests: what the iPad knows of it, a video with no sound said so, the levels its wave is
/// drawn from, and only the stretch marked written, as a sound's file with no picture in it.
final class VideoSoundTests: XCTestCase {
    func testTheLevelsAreTheMeanLoudnessOfEachWindow() {
        var levels = VideoSound.Levels(length: 250, window: 100)
        XCTAssertEqual(levels.levels, [0, 0, 0], "a window for every started hundred milliseconds")
        // 1000 frames a second, two channels: the first 100 ms at 100 and 300, the next at 50 and 50.
        let first = (0..<100).flatMap { _ in [Int16(100), Int16(-300)] }
        let second = (0..<100).flatMap { _ in [Int16(50), Int16(50)] }
        levels.add(first + second, channels: 2, rate: 1000, start: 0)
        XCTAssertEqual(levels.levels, [200, 50, 0])
        // A block that starts later lands in its own window; what is past the length is left out.
        levels.add([Int16](repeating: 80, count: 400), channels: 1, rate: 1000, start: 0.2)
        XCTAssertEqual(levels.levels, [200, 50, 80])
        levels.add([1, 2, 3], channels: 0, rate: 1000, start: 0)
        XCTAssertEqual(levels.levels, [200, 50, 80], "a block with no channels adds nothing")
    }

    func testAnEvenSoundIsEvenHoweverItsBlocksFallAcrossTheWindows() {
        // 1024 frames a block at 44 100 a second: a window's end falls inside a block, and between two frames.
        var levels = VideoSound.Levels(length: 1_000, window: 100)
        let block = [Int16](repeating: -500, count: 2 * 1024)
        for index in 0..<44 { levels.add(block, channels: 2, rate: 44_100, start: Double(index * 1024) / 44_100) }
        XCTAssertEqual(levels.levels, [Int](repeating: 500, count: 10))
        var loudest = VideoSound.Levels(length: 100, window: 100)
        loudest.add([Int16](repeating: .min, count: 4_410), channels: 1, rate: 44_100, start: -0.05)
        XCTAssertEqual(loudest.levels, [32_768], "the loudest sample has a size too, and what is before the start is left out")
    }

    func testAVideosSoundIsKnownAndAVideoWithoutSoundSaysSo() async throws {
        let facts = try await VideoSound.facts(of: intakeVideo()).get()
        XCTAssertEqual(Double(facts.milliseconds), 3_000, accuracy: 100)
        let silent = await VideoSound.facts(of: try intakeVideo(sound: false))
        XCTAssertEqual(silent, .failure(.noSound))
        let nothing = await VideoSound.facts(of: URL(fileURLWithPath: "/tmp/no-such-\(UUID().uuidString).mp4"))
        XCTAssertEqual(nothing, .failure(.unreadable))
    }

    func testTheWaveIsReadFromTheVideosSound() async throws {
        let video = try intakeVideo()
        let read = await VideoSound.levels(of: video, length: 3_000)
        let levels = try XCTUnwrap(read)
        XCTAssertEqual(levels.count, 30, "a level every hundred milliseconds")
        XCTAssertGreaterThan(levels[10], 0, "the tone is heard in the middle")
        let none = await VideoSound.levels(of: try intakeVideo(sound: false), length: 1_000)
        XCTAssertNil(none)
    }

    func testOnlyTheStretchMarkedIsWrittenAndOnlyItsSound() async throws {
        let video = try intakeVideo()
        let written = await VideoSound.extract(video, from: 1_000, to: 2_000, name: "Stretch")
        let sound = try written.get()
        addTeardownBlock { try? FileManager.default.removeItem(at: sound.deletingLastPathComponent()) }
        XCTAssertEqual(sound.lastPathComponent, "Stretch.m4a")
        let asset = AVURLAsset(url: sound)
        let pictures = try await asset.loadTracks(withMediaType: .video)
        XCTAssertTrue(pictures.isEmpty, "no picture is kept")
        let seconds = try await asset.load(.duration).seconds
        XCTAssertEqual(seconds, 1, accuracy: 0.15, "the stretch alone")
        let length = try XCTUnwrap(OriginalSounds.milliseconds(of: sound), "an ordinary recording the app reads")
        XCTAssertEqual(Double(length), 1_000, accuracy: 150)
        XCTAssertTrue(FileManager.default.fileExists(atPath: video.path), "the video is only read")

        let empty = await VideoSound.extract(video, from: 2_000, to: 2_000, name: "Nothing")
        XCTAssertEqual(empty, .failure(.unreadable))
    }

    @MainActor
    func testAStretchBeingWrittenStopsWithItsTaskAndLeavesNothing() async throws {
        let video = try intakeVideo()
        let temporary = FileManager.default.temporaryDirectory
        let folders = { Set(((try? FileManager.default.contentsOfDirectory(atPath: temporary.path)) ?? []).filter { $0.hasPrefix("video-sound-") }) }
        let before = folders()
        // The task starts on the main actor once the test waits for it: it is cancelled by then, as by «Отмена».
        let writing = Task { await VideoSound.extract(video, from: 0, to: 2_000, name: "Stopped") }
        writing.cancel()
        if case .success = await writing.value { XCTFail("a stretch whose writing was stopped gives no sound") }
        XCTAssertEqual(folders(), before, "nothing of it is left")
    }

    func testWantOfFreeSpaceIsToldApartFromOtherFailures() {
        XCTAssertTrue(VideoSound.isOutOfSpace(NSError(domain: AVFoundationErrorDomain, code: AVError.Code.diskFull.rawValue)))
        XCTAssertTrue(VideoSound.isOutOfSpace(NSError(domain: NSCocoaErrorDomain, code: NSFileWriteOutOfSpaceError)))
        let under = NSError(domain: NSPOSIXErrorDomain, code: 1, userInfo: [NSUnderlyingErrorKey: NSError(domain: NSCocoaErrorDomain, code: NSFileWriteOutOfSpaceError)])
        XCTAssertTrue(VideoSound.isOutOfSpace(under))
        XCTAssertFalse(VideoSound.isOutOfSpace(NSError(domain: AVFoundationErrorDomain, code: AVError.Code.unknown.rawValue)))
        XCTAssertFalse(VideoSound.isOutOfSpace(nil))
        XCTAssertEqual(VideoSound.time(2_130).seconds, 2.13, accuracy: 0.0001)
    }
}
