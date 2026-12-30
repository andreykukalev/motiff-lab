import XCTest

@testable import MotiffLab

/// What the sheet shows of the piece, for the frame of its map (kit rules, «Карта пьесы»; SheetInView), and the pages in words.
@MainActor
final class PolkaPieceViewTests: XCTestCase {
    /// The page tells it with each step of a scroll; the frame's stretch and the lines read there are two things.
    func testWhatTheSheetShowsIsThePages() {
        let score = ScoreController(mode: .select)
        XCTAssertNil(score.drawnPlaces.sheet.shown, "before the page has told it there is no frame")
        let shown = SheetInView.Shown(stretch: 100..<5_860, lines: 0..<5_760)
        score.handle(.sheet(shown))
        XCTAssertEqual(score.drawnPlaces.sheet.shown, shown)
    }

    /// The map's frame leads the page with one call at a time, then to where the finger is by then.
    func testTheSheetIsLedToWhereTheFingerIsNow() async {
        let score = ScoreController(mode: .select)
        let page = Led()
        score.scorePage = page
        score.shown = true
        let sheet = PolkaPieceSheet(score: score)
        for start in [0.0, 480, 960, 1_440] { sheet.lead(to: start..<(start + 1_920)) }
        await until { page.starts.last == 1_440 }
        XCTAssertEqual(page.starts, [1_440], "the places passed before the page was asked are left out")
        sheet.lead(to: 0..<1_920)
        await until { page.starts.last == 0 }
        XCTAssertEqual(page.starts, [1_440, 0])
    }

    private final class Led: ScorePage {
        private(set) var starts: [Double] = []

        func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
            if command == .showStretch, let start = (argument as? [String: Any])?["start"] as? Double { starts.append(start) }
            return NSNumber(value: true)
        }

        func post(_ command: PageCommand, _ argument: Any) {}
    }

    /// S17 of the 1.22 screen check: sight-reading says the page under the notes in canvas D-01's words («страница 1 из
    /// 5»), the counter over the notes in its own («стр. 1 из 5»); two in a row as the counter says them.
    func testSightReadingSaysThePageInItsOwnWords() {
        let session = PolkaPieceSession(piece: OpenPiece(id: 9_000_780, title: "None", pages: [], timemap: ""))
        let text = session.text
        session.score.handle(.pages(first: 1, last: 1, count: 5))
        XCTAssertEqual(session.sightReadingPages, text.format("polkaPiece.sightReading.page", "1", "5"))
        XCTAssertEqual(session.pagesInView, text.format("polkaPiece.page", "1", "5"))
        XCTAssertEqual(UIText.of("ru").format("polkaPiece.sightReading.page", "1", "5"), "страница 1 из 5")
        session.score.handle(.pages(first: 1, last: 2, count: 5))
        XCTAssertEqual(session.sightReadingPages, session.pagesInView)
    }
}
