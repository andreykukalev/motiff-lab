import XCTest

@testable import MotiffLab

/// The piece screen as it goes (PolkaPieceLife, `disappeared(saved:)`) and the library's card of the piece left (B1 of the
/// 1.22 screen check: «Недавние» said «ещё не открывали» of Für Elise just closed, as its card was read before the file
/// with its resume point was written, and was not read again).
@MainActor
final class PolkaPieceLeavingTests: XCTestCase {
    func off_testTheLibrarysCardOfThePieceLeftSaysWhereTheMusicianStopped() async throws {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        var piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = ProjectFiles.newURL(for: example.title, in: folder)
        try await ProjectFiles.save(piece: piece.id, to: url)
        piece.file = url
        defer { _ = MusicCore.close(piece: piece.id) }

        // The library's card read as it shows, before the screen has gone: the piece has not been worked from yet.
        let facts = PolkaLibraryFacts(language: "en")
        await facts.want(url)
        XCTAssertNil(try XCTUnwrap(facts.cards[url], "the card is read").stopped)

        let session = PolkaPieceSession(piece: piece)
        session.score.selectionModel.open(piece)
        session.wire()
        await session.offers.asLeft.resume()
        let written = expectation(description: "the file written as the screen went")
        session.disappeared { file in
            XCTAssertEqual(file, url)
            Task {
                await facts.want(file)
                written.fulfill()
            }
        }
        await fulfillment(of: [written], timeout: 10)
        XCTAssertNotNil(facts.cards[url]?.stopped, "the card read again says where the musician stopped")
    }
}
