import XCTest
@testable import MotiffLab

/// «Начать с классики» (v1.17, #62): the pieces the app carries, read from its list in the app, Für Elise first, each file
/// there with its size; the words a card and «Об источнике» say, in both languages; what a copy is added with. Adding and
/// opening a copy: `LibraryModelTests`.
@MainActor
final class StarterPiecesTests: XCTestCase {
    func off_testTheListIsInTheAppFurEliseFirstEveryFileThere() throws {
        let pieces = StarterPieces.all
        XCTAssertEqual(pieces.map(\.id), ["fur-elise", "petzold-minuet-g", "tchaikovsky-old-french-song", "bach-prelude-c", "chopin-prelude-e-minor"])
        XCTAssertEqual(StarterPieces.others.map(\.id), pieces.dropFirst().map(\.id), "all but the example")
        for piece in pieces {
            let data = try XCTUnwrap(piece.data, "\(piece.file) is in the app")
            XCTAssertEqual(piece.bytes, Int64(data.count), "\(piece.file): its size, by which a copy is known")
            XCTAssertEqual(piece.source.licence, "Public Domain", piece.id)
            XCTAssertEqual(piece.source.url.host, "www.mutopiaproject.org", piece.id)
        }
        let example = try XCTUnwrap(OpenPiece.example)
        XCTAssertEqual(StarterPieces.example?.bytes, Int64(example.data.count), "the example the first hints know (E-first-5)")
    }

    func off_testAListThatCannotBeReadIsNoPieces() {
        XCTAssertEqual(StarterPieces.read(nil), [])
        XCTAssertEqual(StarterPieces.read(Data("{\"pieces\": [{\"id\": 1}]}".utf8)), [])
    }

    /// The copy's title, composer and tag, in each language.
    func off_testEveryPieceIsSaidInBothLanguages() throws {
        for language in AppLanguage.all {
            for piece in StarterPieces.all {
                let details = StarterPieces.details(piece, language: language, tag: "Classics")
                XCTAssertEqual(details["title"] as? String, piece.title.of(language))
                XCTAssertEqual(details["composer"] as? String, piece.composer.of(language))
            }
        }
        let minuet = try XCTUnwrap(StarterPieces.all.first { $0.id == "petzold-minuet-g" })
        let details = StarterPieces.details(minuet, language: "ru", tag: "Классика")
        XCTAssertEqual(details["title"] as? String, "Менуэт соль мажор, BWV Anh. 114")
        XCTAssertEqual(details["composer"] as? String, "Кристиан Петцольд")
        XCTAssertEqual(details["tags"] as? [String], ["Классика"])
    }
}
