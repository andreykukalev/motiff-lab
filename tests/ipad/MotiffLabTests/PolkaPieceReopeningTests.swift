import Combine
import XCTest

@testable import MotiffLab

/// The piece opened again in its place from its file (PolkaPieceReopening, `LibraryModel.reopen`; #1496): nothing written on the screen that
/// goes is lost, and a piece the musician left stays left. What opens it: PdfNotesReadingTests, PolkaMaterialsTests, PolkaOtherNotesTests.
@MainActor
final class PolkaPieceReopeningTests: OwnLibraryTestCase {
    /// A PDF without notes in the library, on its screen.
    private func document() async throws -> OpenPiece {
        let picked = folder.appendingPathComponent("Scan.pdf")
        try ScanSupport.scannedPdf(pages: 2).write(to: picked)
        await library.open(.success(picked))
        let piece = try XCTUnwrap(library.piece)
        XCTAssertTrue(piece.isDocument)
        opened.insert(piece.id)
        return piece
    }

    private func openedAgain(after piece: OpenPiece) async throws {
        await until(20) { self.library.piece.map { $0.id != piece.id } ?? true }
        let again = try XCTUnwrap(library.piece)
        XCTAssertNotEqual(again.id, piece.id)
        opened.insert(again.id)
    }

    /// A screen whose last stroke is kept only when it is asked for.
    private final class LateStroke: PieceWorkKeeping {
        let piece: Int32
        private var kept = false

        init(_ piece: Int32) { self.piece = piece }

        func keepLast() async {
            guard !kept else { return }
            kept = true
            let points = [(CGPoint(x: 10, y: 10), 0.5), (CGPoint(x: 90, y: 10), 0.5)]
            guard let stroke = DocumentStroke(id: "late", tool: "pen", colour: "graphite", size: 0.16, page: 1,
                                              box: CGRect(x: 0, y: 0, width: 595, height: 842), points: points) else { return }
            let request = facadeRequest(["strokes": [stroke.fields]]), piece = piece
            _ = await MusicCore.run { PieceCore(piece: piece).send(.documentInkAdd, request) }
        }
    }

    /// The piece opens again from its file: a stroke written on its PDF just before is there.
    func testAStrokeJustWrittenIsThereAsThePieceOpensAgain() async throws {
        let piece = try await document()
        let library = try XCTUnwrap(library), screen = LateStroke(piece.id)
        PieceFileKeeper.shared.keep(piece, with: screen)
        PolkaPieceReopening(library: library).show(piece)
        try await openedAgain(after: piece)
        let pdf = PdfController()
        await pdf.load(piece: try XCTUnwrap(library.piece).id, beside: false, text: UIText.of("en"))
        XCTAssertEqual(pdf.strokes.map(\.id), ["late"])
        withExtendedLifetime(screen) {}
    }

    /// #1496: from the piece's last save until it is there again nothing can be written on the pages that go; where it did not open, the
    /// stylus writes on them as before.
    func testNoStrokeBeginsWhileThePieceOpensAgain() async throws {
        let piece = try await document()
        let library = try XCTUnwrap(library), session = PolkaPdfSession(piece: piece), reopening = PolkaPieceReopening(library: library)
        await session.appeared()
        let ink = session.pdf.ink, file = try XCTUnwrap(piece.file)
        var rested: [Bool] = []
        let following = library.$opening.dropFirst().filter { $0 }.sink { _ in rested.append(!ink.mayBegin(at: .zero)) }
        defer { following.cancel() }
        XCTAssertTrue(ink.mayBegin(at: .zero))

        let data = try Data(contentsOf: file)
        try FileManager.default.removeItem(at: file)
        reopening.show(piece)
        await until(10) { library.failure != nil && !ink.rests }
        XCTAssertEqual(library.piece?.id, piece.id)
        XCTAssertTrue(ink.mayBegin(at: .zero))

        try data.write(to: file)
        reopening.show(piece)
        try await openedAgain(after: piece)
        XCTAssertEqual(rested, [true, true])
        XCTAssertFalse(ink.mayBegin(at: .zero), "the pages before are no more")
    }

    /// The piece opens again by itself: the musician who went back to the library meanwhile, or is deleting it, stays there.
    func testAPieceLeftOrBeingDeletedDoesNotComeBackByItself() async throws {
        let piece = try await document(), library = try XCTUnwrap(library)
        // Left as the opening begins: a fast one may be over before the test looks whether it goes on.
        var left = false
        let leaving = library.$opening.dropFirst().filter { $0 }.first().sink { [weak library] _ in
            library?.piece = nil
            left = true
        }
        await library.reopen(piece)
        XCTAssertTrue(left)
        XCTAssertNil(library.piece)
        leaving.cancel()

        library.piece = piece
        PieceFileKeeper.discard(piece: piece.id)
        await library.reopen(piece)
        XCTAssertEqual(library.piece?.id, piece.id)
        PieceFileKeeper.takeBack(piece: piece.id)
        await library.reopen(piece)
        XCTAssertNotEqual(library.piece?.id, piece.id, "in its own place it does")
        if let again = library.piece { opened.insert(again.id) }
    }
}
