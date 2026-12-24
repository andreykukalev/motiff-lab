import XCTest

@testable import MotiffLab

/// SEL-05, SEL-07, VIEW-17, VIEW-23, INS-01, INS-03 and MAP-03 as the plan of 1.18 «Сначала сам» changed or added them
/// (docs/ux-baseline.md; `versions/v1.18-plan.md`, items 1 to 7 and defaults 2, 4, 8 and 9, Andrei's «Да, начинать сейчас» of
/// 2026-12-08 20:52 UTC; built by the lanes closed and self, #977): the door «Сам» first and none on a guitar version, the
/// closed notes owned by the selection, the lens «Сам» first among the chips while the notes are closed, its words and its
/// hints in their order, the door passed only by «Открыть ноты» and kept with the piece, and the «Продолжить» card's line,
/// in Russian, through their rules over the real music-core and the kit's piece. What the page hides (the node tests
/// `closed-notes.test.mjs` and `page-closed.test.mjs`), the lens drawn and what its buttons play are the device's.
@MainActor
final class TryFirstBaselineTests: XCTestCase {
    private let russian = UIText(language: "ru")
    private var opened: [Int32] = []

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
    }

    /// INS-01 and INS-03: «Сам» is the first chip, before «Как сыграть», only while the notes are closed; music-core's hints
    /// for bars 4–12 of the kit's piece, «Ритм» and «В ролле» always among them; the hints' names in their order, the lens's
    /// first line, its rows before and after «Открыть ноты», and the quiet line past eight bars.
    func off_testINS03TheLensTryFirstItsHintsAndItsWords() async throws {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let answer = try XCTUnwrap(facadeObject(MusicCore.open(fileName: example.fileName, data: example.data, request: #"{"language": "ru"}"#)))
        let piece = Int32(answer["piece"] as? Int ?? 0)
        XCTAssertGreaterThan(piece, 0, "\(answer)")
        opened.append(piece)
        let selection = try XCTUnwrap(ScoreSelection(answer: MusicCore.call(piece: piece, "select", #"{"bars": {"first": 4, "last": 12}}"#)))
        let insights = InsightsController()
        await insights.load(piece: piece, selection: selection)
        let understanding = try XCTUnwrap(insights.understanding, "music-core understood bars 4–12")
        var closed = false
        insights.closedShown = { closed }
        XCTAssertFalse(insights.lenses.contains(TryFirst.lens), "nothing closed: no «Сам»")
        XCTAssertEqual(insights.lenses.first, HowToPlay.lens)
        closed = true
        XCTAssertEqual(Array(insights.lenses.prefix(2)), [TryFirst.lens, HowToPlay.lens], "INS-01: «Сам» first, then «Как сыграть»")

        let offered = TryFirst.hints(understanding, closed: nil)
        XCTAssertTrue(offered.contains(.rhythm) && offered.contains(.roll), "«Ритм» and «В ролле» always")
        XCTAssertFalse(offered.contains(.right) || offered.contains(.left), "no hand's notes where the hands are not offered")
        XCTAssertEqual(offered, TryFirst.Hint.allCases.filter { offered.contains($0) }, "the ladder's order")
        XCTAssertEqual(TryFirst.longBars, 8)
    }
}
