import XCTest

@testable import MotiffLab

/// «Запись и вы» (instruction, part 10; canvas ZV-27, ZV-28): the recording is silent while the musician records themselves, then the segment and their take
/// sound by turns until stopped, «Цикл» is as it was after, and a segment has its own takes.
@MainActor
final class PolkaRecordingTurnsTests: RecordingSessionTestCase {
    private var root: URL!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("Turns-\(UUID().uuidString)", isDirectory: true)
        WalkMicrophone.asked = PretendedMicrophone()
    }

    override func tearDown() async throws {
        WalkMicrophone.asked = nil
        try? FileManager.default.removeItem(at: root)
    }

    /// A session whose sound is ready; the takes its test leaves on this iPad go after it.
    private func session() async throws -> PolkaRecordingSession {
        let session = try await ready()
        if let piece = session.piece.own?.id { addTeardownBlock { TakesStore.standard.removeAll(of: piece) } }
        return session
    }

    private func take(_ id: String, _ moments: Range<Int>?, at seconds: Double = 0) -> Take {
        var take = Take(id: id, onset: 0, end: 0, recorded: Date(timeIntervalSince1970: seconds), milliseconds: 1_000)
        take.moments = moments
        return take
    }

    func testASegmentHasTheTakesThatShareHalfOfItAndMore() {
        let all = [take("same", 1_000..<3_000), take("edgeMoved", 1_300..<3_000), take("inside", 1_000..<1_500), take("away", 5_000..<7_000), take("notes", nil)]
        XCTAssertEqual(PolkaRecordingTurns.takes(all, of: 1_000..<3_000).map(\.id), ["same", "edgeMoved"])
        XCTAssertEqual(PolkaRecordingTurns.takes(all, of: nil).count, 5, "with no segment every one")
    }

    /// A take of a recording is no take of the notes, which would place it in bars.
    func testATakeOfARecordingLiesInNoPlaceOfTheNotes() {
        var taken = take("a", 0..<1_000)
        taken.end = 480
        XCTAssertFalse(taken.lies(within: 0..<960))
    }

    func testTheTakesOfARecordingAreKeptApartAndGoWithThePiece() throws {
        let store = TakesStore(root: root)
        let beside = TakesStore.recording("rec-1", of: "elise")
        try store.begin(take("a", 0..<1_000), in: beside)
        try store.begin(take("b", nil), in: "elise2")
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.folder(of: beside).path))
        store.removeAll(of: "elise")
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.folder(of: beside).path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.folder(of: "elise2").path), "another piece's stay")
    }

    /// The segment is asked for before anything is recorded; the take keeps it, and the recording does not sound meanwhile.
    func testTheRecordingIsSilentWhileTheMusicianRecords() async throws {
        let session = try await session()
        XCTAssertNotNil(session.turns.recordWaits, "no segment yet")
        session.turns.record()
        XCTAssertFalse(session.turns.recording)

        session.player.hold(segment: RecordingSegment(start: 1_000, end: 2_000))
        session.play()
        session.turns.record()
        await until { session.turns.takes.recording }
        XCTAssertTrue(session.turns.recording)
        XCTAssertEqual(session.player.state, .stopped)

        var opened = 0
        let following = session.turns.opens.sink { opened += 1 }
        defer { following.cancel() }
        session.turns.stop()
        XCTAssertEqual(opened, 1, "the panel opens at once")
        await until { session.turns.you != nil }
        XCTAssertEqual(session.turns.you?.moments, 1_000..<2_000)
        session.disappeared()
    }

    /// The end of one is the beginning of the other; pause ends both and gives «Цикл» back.
    func testTheTwoGoByTurnsAndGiveTheCycleBack() async throws {
        let session = try await session()
        session.player.hold(segment: RecordingSegment(start: 0, end: 400))
        session.player.turnCycle(true)
        session.turns.record()
        await until { session.turns.takes.recording }
        session.turns.stop()
        await until { session.turns.turn == .recording }
        XCTAssertFalse(session.player.cycle, "each once")
        await until { session.turns.turn == .you }
        XCTAssertNotNil(session.turns.takes.playing)
        XCTAssertTrue(session.sounding, "the bar shows a pause also while the musician sounds")
        await until { session.turns.turn == .recording }
        session.play()
        XCTAssertNil(session.turns.turn)
        XCTAssertFalse(session.sounding)
        XCTAssertTrue(session.player.cycle)
        session.disappeared()
    }

    func testAnotherSegmentAndATouchEndTheTwo() async throws {
        let session = try await session()
        session.player.hold(segment: RecordingSegment(start: 0, end: 2_000))
        session.turns.record()
        await until { session.turns.takes.recording }
        session.turns.stop()
        await until { session.turns.turn == .recording }
        session.touch(at: 500)
        XCTAssertNil(session.turns.turn)

        session.turns.hear(from: .you)
        XCTAssertEqual(session.turns.turn, .you)
        session.player.hold(segment: RecordingSegment(start: 2_500, end: 3_500))
        await until { session.turns.turn == nil }
        XCTAssertNil(session.turns.takes.playing)
        XCTAssertNil(session.turns.you, "the other segment has no take yet")
        session.disappeared()
    }

    func testTheOneOfTheTwoDeletedStopsThem() async throws {
        let session = try await session()
        session.player.hold(segment: RecordingSegment(start: 0, end: 2_000))
        session.turns.record()
        await until { session.turns.takes.recording }
        session.turns.stop()
        await until { session.turns.turn == .recording }
        let you = try XCTUnwrap(session.turns.you)
        session.turns.remove(you)
        XCTAssertNil(session.turns.turn)
        await until { session.turns.you == nil }
        XCTAssertEqual(session.notice?.offer, .putTakeBack)
        session.turns.takes.putBack()
        await until { session.turns.you != nil }
        XCTAssertEqual(session.turns.you?.id, you.id)
        session.disappeared()
    }
}
