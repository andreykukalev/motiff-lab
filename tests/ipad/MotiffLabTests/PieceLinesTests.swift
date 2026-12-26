import XCTest

@testable import MotiffLab

/// One layout for a piece (1.28, decision record 0047): the lines and pages laid out once are written into the piece, and
/// the notes stand on them from then on, whatever width the bars take and whichever key they are shown in.
final class PieceLinesTests: FacadeFixturesCase {
    private func count(_ kind: String, in page: String) -> Int {
        page.components(separatedBy: "class=\"\(kind)\"").count - 1
    }

    /// How many bars each line of each page holds.
    private func bars(_ pages: [String]) -> [[Int]] {
        pages.map { $0.components(separatedBy: "class=\"system\"").dropFirst().map { count("measure", in: $0) } }
    }

    /// Where every sign stands on the pages; Verovio names what it draws anew each time.
    private func places(_ pages: [String]) -> [[Substring]] {
        pages.map { page in page.matches(of: #/translate\([^)]*\)/#).map(\.output) }
    }

    private func lines(of piece: Int32) throws -> LinesAnswer {
        try XCTUnwrap(PieceCore(piece: piece).linesHere(), "\(reported)")
    }

    private func reopened(_ piece: Int32) async throws -> OpenPiece {
        let file = MusicCore.call(piece: piece, "project.save", nil)
        return try await OpenPiece.open(fileName: "again.motiff.json", data: Data(file.utf8), language: "en").get()
    }

    func testTheLinesDecode() throws {
        let answers = try FacadeAnswerFixturesTests.answers("marks", call: "lines") + FacadeAnswerFixturesTests.answers("marks", call: "lines.set")
        XCTAssertEqual(answers.count, 2)
        for answer in answers {
            XCTAssertEqual(FacadeAnswer.decode(LinesAnswer.self, answer.text, of: "lines"),
                           LinesAnswer(choice: .usual, spacing: nil, starts: [0, 6, 12], pages: [0, 12], settled: true, now: false, size: nil,
                                       usual: LinesAnswer.Bars(least: 6, most: 6), paper: []))
        }
        let numbers = try XCTUnwrap(FacadeAnswerFixturesTests.answers("marks", call: "lines.numbers").first)
        let decoded = try XCTUnwrap(FacadeAnswer.decode(LinesNumbersAnswer.self, numbers.text, of: "lines.numbers"))
        XCTAssertEqual(decoded.numbers.map(\.barsInLine), [2, 3, 4, 5, 6, 8])
        XCTAssertEqual(decoded.numbers.last.map { Array($0.starts.prefix(3)) }, [0, 9, 17], "the pickup stands in the first line")
        XCTAssertEqual(reported, [])
    }

    /// Für Elise stands on its 19 lines (Andrei, 2026-12-25), written into it as it opens; opened again, in another key and
    /// with dense bars it stands on the same ones.
    func testThePieceStandsOnTheLinesItWasFirstLaidOutOn() async throws {
        let example = try XCTUnwrap(OpenPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en").get()
        defer { MusicCore.close(piece: piece.id) }
        let shown = bars(piece.pages)
        XCTAssertEqual(shown.joined().count, 19)
        XCTAssertEqual(shown.joined().reduce(0, +), 106, "every bar, once")
        let kept = try lines(of: piece.id)
        XCTAssertTrue(kept.settled)
        XCTAssertEqual(kept.starts.count, 19)
        XCTAssertEqual(Array(kept.starts.prefix(2)), [0, try XCTUnwrap(shown.first?.first)], "a line begins with the bar after the last one's")
        XCTAssertEqual(kept.pages.count, piece.pages.count)

        let again = try await reopened(piece.id)
        defer { MusicCore.close(piece: again.id) }
        XCTAssertEqual(bars(again.pages), shown, "opened again")
        XCTAssertEqual(try lines(of: again.id), kept)
        for (spacing, semitones) in [("even", 0), ("dense", 0), ("even", 3)] {
            _ = await PieceCore(piece: again.id).setLines(["spacing": spacing]).value
            let engraved = await MusicCore.run { Engraver.engrave(piece: again.id, title: "", semitones: semitones) }
            XCTAssertEqual(bars(try engraved.get().pages), shown, "\(spacing) bars, \(semitones) semitones up")
        }
        XCTAssertEqual(try lines(of: again.id), kept)
        XCTAssertEqual(reported, [])
    }

    /// Dense bars from the first moment are on the lines of even ones: how wide a bar is never moves it.
    func testDenseBarsStandOnTheSameLinesFromTheFirstTime() async throws {
        let example = try XCTUnwrap(OpenPiece.example)
        var laid: [[[Int]]] = []
        for spacing in [LinesAnswer.Spacing.even, .dense] {
            let number = try XCTUnwrap((facadeObject(MusicCore.open(fileName: example.fileName, data: example.data, request: "{}"))?["piece"] as? NSNumber)?.int32Value)
            defer { MusicCore.close(piece: number) }
            let engraved = await MusicCore.run { Engraver.engrave(piece: number, title: "", former: FormerView(spacing: spacing)) }
            laid.append(bars(try engraved.get().pages))
        }
        XCTAssertEqual(laid.first, laid.last)
    }

    /// Notes first laid out in another key: the piece keeps the lines of the notes as written, and they stand on them.
    func testNotesFirstShownInAnotherKeyStandOnTheWrittenNotesLines() async throws {
        let example = try XCTUnwrap(OpenPiece.example)
        for spacing in [LinesAnswer.Spacing.even, .dense] {
            let number = try XCTUnwrap((facadeObject(MusicCore.open(fileName: example.fileName, data: example.data, request: "{}"))?["piece"] as? NSNumber)?.int32Value)
            defer { MusicCore.close(piece: number) }
            var laid: [[[Int]]] = []
            for semitones in [3, 0] {
                let engraved = await MusicCore.run { Engraver.engrave(piece: number, title: "", former: FormerView(spacing: spacing), semitones: semitones) }
                laid.append(bars(try engraved.get().pages))
            }
            XCTAssertEqual(laid.first?.joined().count, 19, "\(spacing) bars")
            XCTAssertEqual(laid.first, laid.last, "\(spacing) bars")
        }
    }

    /// A draft only shown over the piece (E-lines-5): laid out, and nothing of its lines is written anywhere.
    @MainActor
    func testADraftShownOverThePieceKeepsNoLines() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en").get()
        defer { MusicCore.close(piece: piece.id) }
        let added = facadeObject(MusicCore.call(piece: piece.id, "drafts.add", facadeRequest(["bars": ["first": 1, "last": 4], "now": "2026-12-25T10:00:00Z"])))
        let draft = try XCTUnwrap(added?["draft"] as? String)
        let edits = PieceEdits.shared.count(of: piece.id)
        let shown = facadeObject(MusicCore.call(piece: piece.id, "drafts.open", facadeRequest(["draft": draft])))
        let view = try XCTUnwrap((shown?["piece"] as? NSNumber)?.int32Value)
        defer { MusicCore.close(piece: view) }
        let engraved = await MusicCore.run { Engraver.engrave(piece: view, title: "", former: FormerView(spacing: .dense)) }
        XCTAssertFalse(bars(try engraved.get().pages).joined().isEmpty)
        XCTAssertFalse(try lines(of: view).settled)
        XCTAssertEqual([PieceEdits.shared.count(of: view), PieceEdits.shared.count(of: piece.id)], [0, edits])
    }

    /// Notes read from a PDF stand on its lines and pages, none of them over the foot of its page.
    func testNotesFromAPdfStandOnItsLinesAndEveryPageHoldsThem() async throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("backend/Unit/MotiffLab.MusicCore.Tests/Import/Vector/Fixtures/fur-elise-a4.pdf")
        let pdf = try Data(contentsOf: url)
        let printed = try await OpenPiece.open(fileName: "printed.pdf", data: pdf, language: "en").get()
        defer { MusicCore.close(piece: printed.id) }
        let read = facadeObject(MusicCore.call(piece: 0, "scan.vector", facadeRequest(["pdf": pdf.base64EncodedString()])))
        let pages = try XCTUnwrap(read?["pages"] as? [[String: Any]]).compactMap { $0["musicxml"] as? String }
        let joined = facadeObject(MusicCore.call(piece: 0, "scan.join", facadeRequest(["pages": pages])))
        let score = try XCTUnwrap(joined?["score"] as? String)
        _ = MusicCore.call(piece: printed.id, "document.read", facadeRequest([
            "musicXml": Data(score.utf8).base64EncodedString(), "engine": "vector 1", "pages": pages.count, "now": "2026-12-25T10:00:00Z",
        ]))
        let piece = try await reopened(printed.id)
        defer { MusicCore.close(piece: piece.id) }

        let kept = try lines(of: piece.id)
        XCTAssertEqual(kept.choice, .source)
        XCTAssertEqual(kept.spacing, .dense)
        XCTAssertEqual(bars(piece.pages).map(\.count), [6, 7, 6], "the paper's three pages")
        XCTAssertEqual(bars(piece.pages).joined().prefix(6).map { $0 }, [6, 6, 5, 5, 5, 5])
        for spacing in [LinesAnswer.Spacing.even, .dense] {
            let engraved = await MusicCore.run { Engraver.engrave(piece: piece.id, title: piece.title, former: FormerView(spacing: spacing)) }
            XCTAssertEqual(places(try engraved.get().pages), places(piece.pages), "dense as the paper, whatever is asked for (\(spacing))")
        }
        let shape = try XCTUnwrap(ReferenceEngraving.viewBox(piece.pages[0]))
        for page in piece.pages {
            // The view box is half of the page's units (scale 50).
            XCTAssertLessThanOrEqual(try XCTUnwrap(PieceSheet.lowestLine(of: page)) + Double(2 * PieceSheet.foot), Double(shape.height) * 2 + 2)
        }
    }

    /// The sheet: the usual one, the former one for the lines of before, and a PDF's, its notes as large as on the paper.
    func testTheSheetIsMadeForTheLines() throws {
        func sheet(_ choice: LinesAnswer.Choice, _ size: LinesAnswer.Size? = nil, former: Int? = nil) -> PieceSheet {
            PieceSheet(LinesAnswer(choice: choice, spacing: nil, starts: [], pages: [], settled: false, now: false, size: size, former: former))
        }
        XCTAssertEqual([sheet(.usual).width, sheet(.usual).height, sheet(.usual).sides], [1900, 2687, 150])
        XCTAssertEqual([sheet(.now).width, sheet(.now).height], [2100, 2970])
        XCTAssertEqual(sheet(.now, former: 150).width, 1400, "the notes half as large again, as «Размер нот» had them")
        let large = LinesAnswer(choice: .usual, spacing: nil, starts: [], pages: [], settled: false, now: false, size: nil, former: 130)
        XCTAssertEqual(PieceSheet(former: large, stretch: 1, spacing: .even)?.width, 1615)
        XCTAssertEqual(PieceSheet(former: large, stretch: 1.286, spacing: .dense)?.width, 2077, "a page whole was wider for its height")
        XCTAssertNil(PieceSheet(former: LinesAnswer(choice: .now, spacing: nil, starts: [], pages: [], settled: false, now: true), stretch: 1.286, spacing: .even), "the usual size: the A4 page in every view")
        let elise = sheet(.source, .init(staff: 7.03, line: 189.82))
        XCTAssertEqual([elise.width, elise.sides], [2151, 103], "an A4 page: a staff is as large a part of it as on paper")
        XCTAssertEqual(sheet(.source, .init(staff: 7.2, line: 100)).width, 1400, "a small sheet: two centimetres at each side")
        XCTAssertEqual(sheet(.source, .init(staff: 7.2, line: 250)).width, 2700, "a wide one: one")
        XCTAssertEqual(sheet(.source).width, 1900, "a file that does not say how large its notes are")
        XCTAssertEqual(sheet(.usual, .init(staff: 7.03, line: 189.82)).width, 1900, "the paper's size is for its lines alone")
    }

    /// A page whose last staff runs over the foot: its lines come closer, and what that does not save every page grows by.
    func testTheSheetGrowsByWhatCloserLinesDoNotSave() throws {
        let kept = LinesAnswer(choice: .usual, spacing: nil, starts: [1], pages: [1], settled: true, now: false, size: nil)
        func page(lines: Int, lowest: Int) -> String {
            let staff = (0..<5).map { "<path d=\"M0 \(lowest * 10 - 720 + $0 * 180) L900 \(lowest * 10 - 720 + $0 * 180)\" stroke-width=\"13\" />" }.joined()
            return String(repeating: "<g class=\"system\">", count: lines) + "<g class=\"staff\">\(staff)</g>"
        }
        let sheet = PieceSheet(kept)
        XCTAssertEqual(PieceSheet.lowestLine(of: page(lines: 5, lowest: 2000)), 2000)
        XCTAssertNil(sheet.holding([page(lines: 5, lowest: 2287)]), "it ends at the foot's margin")
        let closer = try XCTUnwrap(sheet.holding([page(lines: 5, lowest: 2287 + 360)]))
        XCTAssertEqual([closer.gap, closer.height], [4, 2687], "four gaps of 90 save it")
        let higher = try XCTUnwrap(sheet.holding([page(lines: 5, lowest: 2287 + 400), page(lines: 7, lowest: 2287 + 500)]))
        XCTAssertEqual([higher.gap, higher.height], [4, 2687 + 40])
        XCTAssertEqual(try XCTUnwrap(higher.holding([page(lines: 5, lowest: 2287 + 50)])).height, 2687 + 50, "closer already: it grows by the rest")
        let free = PieceSheet(LinesAnswer(choice: .usual, spacing: nil, starts: [], pages: [], settled: false, now: false, size: nil))
        XCTAssertNil(free.holding([page(lines: 5, lowest: 2900)]), "Verovio parts the pages itself")
    }
}
