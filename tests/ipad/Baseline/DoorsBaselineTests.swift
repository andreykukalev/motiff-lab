import XCTest

@testable import MotiffLab

/// SEL-05, SEL-06, SEL-07 and VIEW-22 (docs/ux-baseline.md; the plan of 1.15 «Путь фразы», items 1, 3, 4 and 5, Andrei's
/// «реализуй как понял» of 2026-12-07 18:32 UTC; built in 1.15 by the doors lane, #962; the plan of 1.16 «Как сыграть»,
/// item 4, Andrei's «1.16 давай» of 2026-12-08 01:03 UTC, built by the path lane, #967): the doors on the shelf, «Дальше»
/// by the selection's own length, the one door filled once the selection was heard whole, the doors passed kept with the
/// piece and «Продолжить · …», and «Знакомство» on a piece's first open, in Russian, through their rules over the
/// selection, the piece's phrases, music-core's map and its path memory. The shelf drawn, its room, the strip and the
/// sound are the walk's and the device's.
@MainActor
final class DoorsBaselineTests: XCTestCase {
    /// The pieces opened in music-core for a test, and the project files it saved.
    private var opened: [Int32] = []
    private var files: [URL] = []

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
        for file in files { try? FileManager.default.removeItem(at: file) }
        files = []
    }

    /// SEL-06: «Дальше» goes on by the bars the selection touches: bars 9–10 offer the next two, 11–12, and the two with
    /// them, 9–12; at the piece's end both stand dimmed and say why; a found phrase selected exactly goes on by phrases.
    /// «С фразы N» is the phrase the music stands in, else the first.
    func testSEL06NextGoesOnByTheSelectionsOwnLength() throws {
        let bars9to10 = ScoreSelection(onset: 15_360, end: 19_200, firstBar: 9, lastBar: 10)
        let next = SelectionNext.steps(selection: bars9to10, lastBar: 32, phrases: nil)
        XCTAssertEqual(next.steps.map(\.move), [.nextBars(2), .withBars(2)])
        XCTAssertEqual(next.steps.map(\.target), [.bars(11, 12), .bars(9, 12)])
        XCTAssertFalse(next.atEnd)
        let atEnd = SelectionNext.steps(selection: ScoreSelection(onset: 0, end: 1, firstBar: 31, lastBar: 32), lastBar: 32, phrases: nil)
        XCTAssertEqual(atEnd.steps.map(\.target), [nil, nil], "the piece's end: dimmed")
        XCTAssertTrue(atEnd.atEnd)

        let phrases = try XCTUnwrap(PiecePhrases(answer: """
            {"units": [{"number": 1, "firstBar": 1, "lastBar": 4, "onset": 0, "end": 7680},
                       {"number": 2, "firstBar": 5, "lastBar": 8, "onset": 7680, "end": 15360}], "anchors": [], "unmatched": 0}
            """))
        let phrase1 = ScoreSelection(onset: 0, end: 7680, firstBar: 1, lastBar: 4)
        let byPhrase = SelectionNext.steps(selection: phrase1, lastBar: 32, phrases: phrases)
        XCTAssertEqual(byPhrase.steps.map(\.move), [.toPhrase(2), .withPhrase(2)])
        XCTAssertEqual(byPhrase.steps.map(\.target), [.span(7680..<15_360), .span(0..<15_360)])
        XCTAssertEqual(SelectionNext.startPhrase(phrases, at: 9000)?.number, 2, "«С фразы N»: where the music stands")
        XCTAssertEqual(SelectionNext.startPhrase(phrases, at: 99_999)?.number, 1, "else the first")
    }
}
