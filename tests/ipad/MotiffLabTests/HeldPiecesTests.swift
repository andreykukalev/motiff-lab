import XCTest

@testable import MotiffLab

/// The pieces open out of sight (`HeldPieces`; behavior.md, part 11), over the real library and music-core: one of the stack stays open as
/// another takes the screen and comes back the same, any other is closed, and nothing is written over what somebody else wrote.
@MainActor
final class HeldPiecesTests: OwnLibraryTestCase {
    private var stack: Set<URL> = []
    private var a: URL!, b: URL!, c: URL!
    private var held: HeldPieces { library.held }

    override func setUp() async throws {
        try await super.setUp()
        (a, b, c) = (try KitPiece.file("A", id: "p_a", in: folder), try KitPiece.file("B", id: "p_b", in: folder), try KitPiece.file("C", id: "p_c", in: folder))
        stack = [a, b]
        held.stays = { [weak self] in self?.stack.contains($0) ?? false }
        await library.reload()
    }

    /// The piece of `file` opened, its changes kept in it as its screen has them.
    @discardableResult
    private func open(_ file: URL) async throws -> OpenPiece {
        await library.openProject(file)
        let piece = try XCTUnwrap(library.piece)
        XCTAssertEqual(piece.file, file)
        opened.insert(piece.id)
        PieceFileKeeper.shared.keep(piece)
        return piece
    }

    private func isOpenInCore(_ piece: OpenPiece) async -> Bool {
        await MusicCore.run { !PieceEdits.refused(PieceCore(piece: piece.id).send(.projectSave)) }
    }

    func testAPieceOfTheStackComesBackAsItWas() async throws {
        var quiet = 0
        held.quiets = { quiet += 1 }
        let first = try await open(a)
        let second = try await open(b)
        XCTAssertEqual(held.left.map(\.id), [first.id])
        XCTAssertEqual(quiet, 1, "its sound stops where it is")
        let back = try await open(a)
        XCTAssertEqual(back.id, first.id, "the same open piece, with its steps")
        XCTAssertEqual(held.left.map(\.id), [second.id])
        await held.close(held.left)
    }

    func testAPieceOutOfTheStackIsClosed() async throws {
        let first = try await open(c)
        try await open(a)
        XCTAssertTrue(held.left.isEmpty)
        let open = await isOpenInCore(first)
        XCTAssertFalse(open)
    }

    func testAPieceTakenOffTheStackIsClosedOnceVernutIsOver() async throws {
        let first = try await open(a)
        try await open(b)
        await held.closeThoseOut()
        XCTAssertEqual(held.left.map(\.id), [first.id])
        stack = [b]
        await held.closeThoseOut()
        XCTAssertTrue(held.left.isEmpty)
        let open = await isOpenInCore(first)
        XCTAssertFalse(open)
    }

    /// A pass of the sync brought another version of a piece aside: it is not written over, and opens from its file.
    func testAPieceWhoseFileIsAnothersByNowOpensAnew() async throws {
        let first = try await open(a)
        try await open(b)
        let brought = try Data(contentsOf: c)
        try brought.write(to: a, options: .atomic)
        let again = try await open(a)
        XCTAssertNotEqual(again.id, first.id)
        let old = await isOpenInCore(first)
        XCTAssertFalse(old, "the one its file is no more is gone, not kept to come back over it")
        try await open(b)
        try Data(contentsOf: b).write(to: a, options: .atomic)
        let theirs = try Data(contentsOf: a)
        let sounding = await held.closeChanged(under: library.piece)
        XCTAssertFalse(sounding, "the one on the screen is its own")
        XCTAssertTrue(held.left.isEmpty)
        XCTAssertEqual(try Data(contentsOf: a), theirs)
    }

    /// Under the library in silence the piece gives its file to the sync and the reading of notes; asked back, it takes it again.
    func testTheFileOfASilentPieceUnderTheLibraryIsFree() async throws {
        let piece = try await open(c)
        XCTAssertEqual(held.inUse(library.piece), c)
        let sounding = await held.frees(piece) { false }
        XCTAssertFalse(sounding)
        XCTAssertEqual(held.inUse(library.piece), c, "it sounds")
        let silent = await held.frees(piece) { true }
        XCTAssertTrue(silent)
        XCTAssertNil(held.inUse(library.piece))
        XCTAssertTrue(held.takes(piece))
        XCTAssertEqual(held.inUse(library.piece), c)
        _ = await held.frees(piece) { true }
        try Data(contentsOf: b).write(to: c, options: .atomic)
        XCTAssertFalse(held.takes(piece))
        let changed = await held.closeChanged(under: library.piece)
        XCTAssertTrue(changed)
    }

    /// Asked for while it lies under the library, the piece open is not opened again.
    func testThePieceOpenIsOnlyShownAgain() async throws {
        var again = 0
        held.again = { again += 1 }
        let piece = try await open(c)
        let same = try await open(c)
        XCTAssertEqual(piece.id, same.id)
        XCTAssertEqual(again, 1)
        XCTAssertTrue(library.isOpen(c))
        XCTAssertFalse(library.isOpen(a))
    }

    // MARK: - Made ready (PiecesAhead)

    func testAPieceMadeReadyIsTakenUnlessItsFileChanged() async throws {
        let ahead = PiecesAhead(library: library, stack: { [a, b, c] in [a!, b!, c!] }, mayWork: { true })
        held.ahead = { await ahead.take($0) }
        let first = try await open(a)
        await ahead.makeReady()
        let waits = await ahead.take(b)
        let ready = try XCTUnwrap(waits)
        opened.insert(ready.id)
        XCTAssertNotEqual(ready.id, first.id)
        let twice = await ahead.take(b)
        XCTAssertNil(twice, "taken once")
        try Data(contentsOf: b).write(to: c, options: .atomic)
        let old = await ahead.take(c)
        XCTAssertNil(old)
        ahead.letGo()
    }

    func testTheNextOfTheStackAreMadeReadyFirstAndNoMoreThanFit() {
        let files = (0..<12).map { URL(fileURLWithPath: "/stack/\($0)") }
        func names(_ files: [URL]) -> [String] { files.map(\.lastPathComponent) }
        XCTAssertEqual(names(PiecesAhead.wanted(files, after: files[9], isOpen: { $0 == files[11] }, bytes: { _ in 1 })),
                       ["10", "0", "1", "2", "3", "4", "5", "6"])
        XCTAssertEqual(names(PiecesAhead.wanted(files, after: nil, isOpen: { _ in false }, bytes: { $0 == files[1] ? 1 << 30 : 30 << 20 })), ["0", "2"],
                       "one too large does not stand in the way of the rest")
    }
}
