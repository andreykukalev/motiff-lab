import XCTest

@testable import MotiffLab

/// The one writer of the open pieces' files (PieceFileKeeper; the 1.25 breakage test): one write of a file at a time,
/// changes in a row in one more write, the last one kept, none for a piece that has no file to change. The writes here
/// go to a stand-in that counts them; what goes to a real file is PolkaPieceKeptAtOnceTests'.
@MainActor
final class PieceFileKeeperTests: XCTestCase {
    private let edits = PieceEdits()
    private let file = URL(fileURLWithPath: "/tmp/keeper/elise.motiff.json")

    /// What the writes met: how many began and at most how many at once, the pieces written, and the changes made by
    /// the time each began.
    private actor Disk {
        private(set) var pieces: [Int32] = []
        private(set) var changes: [Int] = []
        private(set) var most = 0
        private var running = 0
        private var failures: Int

        init(failures: Int = 0) { self.failures = failures }

        func write(_ piece: Int32, _ made: Int) async throws {
            pieces.append(piece)
            changes.append(made)
            running += 1
            most = max(most, running)
            try? await Task.sleep(for: .milliseconds(30))
            running -= 1
            if failures > 0 {
                failures -= 1
                throw ProjectError(.notSaved)
            }
        }
    }

    private func writing(to disk: Disk) -> PieceFileKeeper {
        PieceFileKeeper(edits: edits) { [edits] piece, _, _ in try await disk.write(piece, edits.count(of: piece)) }
    }

    private func open(_ id: Int32, readOnly: Bool = false) -> OpenPiece {
        var piece = OpenPiece(id: id, title: "Elise", pages: [], timemap: "", file: file)
        if readOnly {
            piece.own = PieceSummary(answer: #"{"project": {"id": "p-1"}}"#)
            piece.own?.readOnly = true
        }
        return piece
    }

    /// A phrase's edit made by music-core, as `MusicCore.call` tells it.
    private func edit(_ piece: Int32, _ keeper: PieceFileKeeper) {
        edits.answered("phrases.edit", on: piece, "{}")
        keeper.edited(piece)
    }

    func testChangesInARowAreOneMoreWriteThatHoldsTheLast() async {
        let disk = Disk()
        let keeper = writing(to: disk)
        keeper.keep(open(9_100_001))
        edit(9_100_001, keeper)
        try? await Task.sleep(for: .milliseconds(10))
        for _ in 0..<20 { edit(9_100_001, keeper) }
        await keeper.settled(9_100_001)
        let (written, most) = await (disk.changes, disk.most)
        XCTAssertEqual(written.last, 21, "the last change is in the file")
        XCTAssertLessThanOrEqual(written.count, 3, "not a write for each")
        XCTAssertEqual(most, 1, "one write of the file at a time")
        await keeper.settled(9_100_001)
        let again = await disk.changes.count
        XCTAssertEqual(again, written.count, "nothing changed since: nothing is written")
    }

    /// A caller's own save beside the piece's changes (its details, the screen as it goes) waits its turn too.
    func testASaveAskedForBesideTheChangesNeverRunsWithAnother() async throws {
        let disk = Disk()
        let keeper = writing(to: disk)
        keeper.keep(open(9_100_002))
        let saves = (0..<5).map { _ in
            edit(9_100_002, keeper)
            return Task { try await keeper.save(9_100_002, to: self.file) }
        }
        for save in saves { try await save.value }
        let most = await disk.most
        XCTAssertEqual(most, 1)
    }

    /// A screen that keeps something in its own time, with one change it has not made yet.
    private final class Screen: PieceWorkKeeping {
        var last: (() -> Void)?
        var isAtWork = false
        private(set) var resting = false

        func rests(_ on: Bool) { resting = on }

        func keepLast() async {
            last?()
            last = nil
        }
    }

    /// What a screen has not told music-core yet is asked for before the file is settled; one that has gone is not asked.
    func testAScreensLastChangeIsAskedForBeforeTheFileIsSettled() async {
        let disk = Disk()
        let keeper = writing(to: disk)
        let screen = Screen()
        var gone: Screen? = Screen()
        gone?.last = { XCTFail("the screen has gone") }
        screen.last = { self.edits.answered("resume.save", on: 9_100_009, "{}") }
        keeper.keep(open(9_100_009), with: gone)
        gone = nil
        keeper.keep(open(9_100_009), with: screen)
        await keeper.settled(9_100_009)
        let written = await disk.changes
        XCTAssertEqual(written, [1])
    }

    /// #1496: before a piece opens again its screens end what the hand is at, take no more, and only then is the file settled.
    func testAPieceAboutToOpenAgainTakesNoMoreWork() async {
        let disk = Disk()
        let keeper = writing(to: disk)
        let screen = Screen()
        screen.isAtWork = true
        screen.last = {
            XCTAssertTrue(screen.resting)
            self.edits.answered("document.ink.add", on: 9_100_010, "{}")
        }
        keeper.keep(open(9_100_010), with: screen)
        let resting = Task { await keeper.rest(9_100_010) }
        try? await Task.sleep(for: .milliseconds(150))
        XCTAssertFalse(screen.resting)
        screen.isAtWork = false
        await resting.value
        XCTAssertTrue(screen.resting)
        let written = await disk.changes
        XCTAssertEqual(written, [1])
        keeper.goOn(9_100_010)
        XCTAssertFalse(screen.resting)
    }

    func testAWriteThatFailedIsMadeAgainAsTheAppIsLeft() async {
        let disk = Disk(failures: 1)
        let keeper = writing(to: disk)
        keeper.keep(open(9_100_003))
        edit(9_100_003, keeper)
        await keeper.settled(9_100_003)
        let written = await disk.changes
        XCTAssertEqual(written, [1, 1])
    }

    /// The write that waits its turn as the app is left may fail too.
    func testAWaitingWriteThatFailsIsMadeAgainAsTheAppIsLeft() async {
        let disk = Disk(failures: 2)
        let keeper = writing(to: disk)
        keeper.keep(open(9_100_008))
        edit(9_100_008, keeper)
        try? await Task.sleep(for: .milliseconds(10))
        edit(9_100_008, keeper)
        await keeper.settled(9_100_008)
        let written = await disk.changes
        XCTAssertEqual(written, [1, 2, 2])
    }

    func testAReadOnlyPieceARefusalAndAReadingWriteNothing() async {
        let disk = Disk()
        let keeper = writing(to: disk)
        keeper.keep(open(9_100_004, readOnly: true))
        edit(9_100_004, keeper)
        await keeper.settled(9_100_004)
        keeper.keep(open(9_100_005))
        edits.answered("phrases.edit", on: 9_100_005, #"{"error":"badRequest","message":"No."}"#)
        edits.answered("phrases", on: 9_100_005, "{}")
        keeper.edited(9_100_005)
        await keeper.settled(9_100_005)
        let written = await disk.pieces
        XCTAssertEqual(written, [])
    }

    /// The piece opened again from its file: a change that comes late to the one closed is not written over it.
    func testAFileBelongsToThePieceThatOpenedItLast() async {
        let disk = Disk()
        let keeper = writing(to: disk)
        keeper.keep(open(9_100_006))
        keeper.keep(open(9_100_007))
        edit(9_100_006, keeper)
        await keeper.settled(9_100_006)
        edit(9_100_007, keeper)
        await keeper.settled(9_100_007)
        let written = await disk.pieces
        XCTAssertEqual(written, [9_100_007])
    }

    /// Whether the piece out of sight is still what its file has (HeldPieces): so after its own write, not after anybody else's, though the
    /// file's date was put back (`PieceDetailsFile`), nor once the file is gone.
    func testAFileWrittenByAnotherIsNoLongerThePieces() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("own-\(UUID().uuidString).motiff.json")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("one".utf8).write(to: file, options: .atomic)
        let keeper = PieceFileKeeper(edits: edits) { _, url, _ in try Data("two".utf8).write(to: url, options: .atomic) }
        keeper.keep(OpenPiece(id: 9_100_050, title: "Elise", pages: [], timemap: "", file: file))
        XCTAssertTrue(keeper.isOwn(9_100_050))
        try await keeper.save(9_100_050, to: file)
        XCTAssertTrue(keeper.isOwn(9_100_050), "its own write")
        let date = try XCTUnwrap(try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date)
        try Data("two".utf8).write(to: file, options: .atomic)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path)
        XCTAssertFalse(keeper.isOwn(9_100_050))
        try await keeper.save(9_100_050, to: file)
        XCTAssertTrue(keeper.isOwn(9_100_050))
        try FileManager.default.removeItem(at: file)
        XCTAssertFalse(keeper.isOwn(9_100_050))
        keeper.closed(9_100_050)
        XCTAssertTrue(keeper.isOwn(9_100_050), "nothing of it is kept")
    }

    /// Opened again from its file, the piece before is not to be written there any more, however late somebody asks.
    func testTheFileOfAPieceOpenedAgainIsTheLastOnes() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("own-\(UUID().uuidString).motiff.json")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("one".utf8).write(to: file, options: .atomic)
        let keeper = PieceFileKeeper(edits: edits) { _, _, _ in }
        for id: Int32 in [9_100_051, 9_100_052] { keeper.keep(OpenPiece(id: id, title: "Elise", pages: [], timemap: "", file: file)) }
        XCTAssertFalse(keeper.isOwn(9_100_051))
        XCTAssertTrue(keeper.isOwn(9_100_052))
    }
}
