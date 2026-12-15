import XCTest
@testable import MotiffLab

/// «Начать с классики» (v1.17, #62): the pieces the app carries, read from its list in the app, Für Elise first, each file
/// there with its size; the words a card and «Об источнике» say, in both languages; what a copy is added with. Adding and
/// opening a copy: `LibraryModelTests`.
@MainActor
final class StarterPiecesTests: XCTestCase {
    func testTheListIsInTheAppFurEliseFirstEveryFileThere() throws {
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

    func testAListThatCannotBeReadIsNoPieces() {
        XCTAssertEqual(StarterPieces.read(nil), [])
        XCTAssertEqual(StarterPieces.read(Data("{\"pieces\": [{\"id\": 1}]}".utf8)), [])
    }

    /// A card's and «Об источнике»'s words, and the copy's title, composer and tag, in each language.
    func testEveryPieceIsSaidInBothLanguages() throws {
        for language in AppLanguage.all {
            let text = UIText(language: language)
            for piece in StarterPieces.all {
                for key in ["starter.period.\(piece.period)", "starter.level.\(piece.level)"] {
                    XCTAssertNotEqual(text[key], key, "\(language): \(key)")
                }
                let details = StarterPieces.details(piece, language: language, tag: text["starter.tag"])
                XCTAssertEqual(details["title"] as? String, piece.title.of(language))
                XCTAssertEqual(details["composer"] as? String, piece.composer.of(language))
            }
        }
        let ru = UIText(language: "ru")
        let minuet = try XCTUnwrap(StarterPieces.all.first { $0.id == "petzold-minuet-g" })
        let details = StarterPieces.details(minuet, language: "ru", tag: ru["starter.tag"])
        XCTAssertEqual(details["title"] as? String, "Менуэт соль мажор, BWV Anh. 114")
        XCTAssertEqual(details["composer"] as? String, "Кристиан Петцольд")
        XCTAssertEqual(details["tags"] as? [String], ["Классика"])
        XCTAssertEqual(ru["starter.title"], "Начать с классики")
        XCTAssertEqual(ru["starter.about"], "Об источнике")
    }

    /// «Об источнике» names the edition, the printed one it is based on, and who typeset it; a printed edition Mutopia
    /// does not name is left out, never shown empty (E-starter-6).
    func testTheSourceLeavesOutWhatTheEditionDoesNotName() throws {
        let text = UIText(language: "ru")
        let minuet = try XCTUnwrap(StarterPieces.all.first { $0.id == "petzold-minuet-g" })
        XCTAssertEqual(StarterSource.facts(minuet.source, text).map(\.value), ["Mutopia-2017/01/19-75", "Bach-Gesellschaft", "Allen Garvin"])
        let prelude = try XCTUnwrap(StarterPieces.all.first { $0.id == "bach-prelude-c" })
        XCTAssertEqual(StarterSource.facts(prelude.source, text).map(\.label), ["Издание", "Набор"])
    }

    /// The licences in Settings · About name every piece the app carries, each linked to its edition's page.
    func testTheLicencesNameEveryPiece() {
        let entry = Licences.starterEntry(UIText(language: "en"))
        let links = Set(Licences.linked(entry.markdown).runs.compactMap { $0.link?.absoluteString })
        for piece in StarterPieces.all {
            XCTAssertTrue(links.contains(piece.source.url.absoluteString), piece.id)
        }
        XCTAssertEqual(entry.name, "Pieces in the app")
    }
}
