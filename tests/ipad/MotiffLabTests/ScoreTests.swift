import XCTest

@testable import MotiffLab

/// Opening a piece as the app does: music-core's MEI laid out by Verovio on A4 pages in Leland.
final class ScoreTests: XCTestCase {
    /// Four pages of the usual sheet (`PieceSheet`): the web app's A4 options (Engraver.a4Leland = A4_LAYOUT: scale 50, 20 mm
    /// margins at the top and the bottom, the systems spread down each page and closer together, #521 section 14) on a page
    /// 1900 wide, whose notes are a tenth larger than on A4's 2100.
    func testTheExampleOpensOnFourPages() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let clock = ContinuousClock()
        let start = clock.now
        let result = await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title)
        let elapsed = clock.now - start
        let piece = try result.get()
        defer { _ = MusicCore.close(piece: piece.id) }
        XCTAssertEqual(piece.title, "Für Elise")
        XCTAssertEqual(piece.pages.count, 4)
        XCTAssertTrue(piece.pages.allSatisfy { $0.contains("<svg") })
        XCTAssertNotNil(piece.appWrittenBars, "a MusicXML file is the notes' record, so the engraving counts the bars the app wrote")
        print("OPEN-AND-ENGRAVE \(elapsed)")
    }

    /// #330, criterion 2: a MusicXML file opened with no title given is titled by its score's work title, as the library's
    /// line shows it (music-core's `PieceDetails`), not by the file's name; a file whose score names none, by its name.
    func testAnImportedScoreIsTitledByItsWorkTitleElseByItsFileName() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let named = try await OpenPiece.open(fileName: "downloaded-123.musicxml", data: example.data, language: "en").get()
        defer { _ = MusicCore.close(piece: named.id) }
        XCTAssertEqual(named.title, "Für Elise", "the score's work title, not the file's name")

        let untitled = Data(String(decoding: example.data, as: UTF8.self)
            .replacingOccurrences(of: #"<work-title>[^<]*</work-title>"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"<movement-title>[^<]*</movement-title>"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"<credit\b[\s\S]*?</credit>"#, with: "", options: .regularExpression).utf8)
        let byName = try await OpenPiece.open(fileName: "Bagatelle.musicxml", data: untitled, language: "en").get()
        defer { _ = MusicCore.close(piece: byName.id) }
        XCTAssertEqual(byName.title, "Bagatelle", "no title in the score: the file's name")
    }

    /// «Ровные» bars (testing item 35) have Verovio's spacing by length on the A4 page, «Плотные» its own by the notes, and
    /// between them the notes that would touch take their part of each.
    func testEvenBarsSpaceTheBarsByTheirLength() throws {
        let even = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(Engraver.a4(evenness: 1).utf8)) as? [String: Any])
        XCTAssertEqual((even["spacingLinear"] as? NSNumber)?.doubleValue, 0.08)
        XCTAssertEqual((even["spacingNonLinear"] as? NSNumber)?.doubleValue, 0.9)
        // The music starts just below the floating bar (#479 item 12): the paper's top margin, not the web screen's 500.
        XCTAssertEqual((even["pageMarginTop"] as? NSNumber)?.intValue, 200)
        // Balanced margins and the systems spread down the page, the notes keeping their size (#521 section 14).
        XCTAssertEqual((even["pageMarginBottom"] as? NSNumber)?.intValue, 200)
        XCTAssertEqual(even["justifyVertically"] as? Bool, true)
        XCTAssertEqual((even["scale"] as? NSNumber)?.intValue, 50)
        let byNotes = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(Engraver.a4(evenness: 0).utf8)) as? [String: Any])
        XCTAssertEqual((byNotes["spacingNonLinear"] as? NSNumber)?.doubleValue, 0.6)
        let half = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(Engraver.a4(evenness: 0.5).utf8)) as? [String: Any])
        XCTAssertEqual(try XCTUnwrap(half["spacingLinear"] as? NSNumber).doubleValue, 0.165, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(half["spacingNonLinear"] as? NSNumber).doubleValue, 0.75, accuracy: 0.0001)
    }

    /// Testing log item 26 (2026-11-06): the example is Für Elise whole, one piano part, as on the web.
    func testTheAppsExampleIsTheWholePiece() async throws {
        let example = try XCTUnwrap(OpenPiece.example, "the example piece is in the app")
        let opened = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(MusicCore.open(fileName: example.fileName, data: example.data, request: #"{"language": "en"}"#).utf8)) as? [String: Any])
        let summary = try XCTUnwrap(opened["summary"] as? [String: Any], "\(opened)")
        _ = MusicCore.close(piece: Int32(opened["piece"] as? Int ?? 0))
        XCTAssertEqual(summary["noteCount"] as? Int, 902)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        XCTAssertEqual(piece.title, "Für Elise")
        // The whole piece: four full A4 pages since the systems spread down each page (#521 section 14).
        XCTAssertGreaterThanOrEqual(piece.pages.count, 4)
    }

    /// «Как напечатано» (v1.4): the notation answer's "appWrittenBarCount" is the engraving's bars the app wrote itself, 0
    /// on Für Elise's first bars, whose record fits; another count as it is, and null (notes with no record) as none.
    func testTheBarsTheAppWroteDecode() throws {
        let notation = try XCTUnwrap(FacadeAnswerFixturesTests.answers("variation").compactMap { facadeObject($0.text) }.first { $0["mei"] != nil })
        XCTAssertEqual(Engraving.appWrittenBars(in: notation), 0, "the file's record fits every bar")
        XCTAssertEqual(Engraving.appWrittenBars(in: notation.merging(["appWrittenBarCount": 4]) { $1 }), 4)
        XCTAssertNil(Engraving.appWrittenBars(in: notation.merging(["appWrittenBarCount": NSNull()]) { $1 }), "no record")
        XCTAssertNil(Engraving.appWrittenBars(in: [:]))
    }

    func testAFileThatIsNoMusicSaysWhy() async {
        let result = await OpenPiece.open(fileName: "notes.mid", data: Data("not midi".utf8), language: "en")
        guard case .failure(let error) = result else { return XCTFail("a text file opened as MIDI") }
        XCTAssertFalse(error.message.isEmpty)
    }

    func testAKeyWithNoWordsIsSaidAsTheKey() {
        XCTAssertEqual(UIText(language: "en")["no.such.key"], "no.such.key")
    }
}
