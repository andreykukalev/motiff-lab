import XCTest

@testable import MotiffLab

/// The bars VoiceOver has over the notes (PolkaSpokenBars): they lie over the bars the page draws after every new layout of
/// the same pages (#1227: a piece opened again had them beside the notes) and wherever a scroll takes the notes.
@MainActor
final class PolkaSpokenBarsTests: XCTestCase {
    private let page = DrawnScorePage()

    /// The kit's piece, its page having drawn every bar 100 wide from `left` on, a line each.
    private func opened(left: Double) async throws -> (kit: OpenedKitSession, spoken: PolkaSpokenBars) {
        let kit = try await OpenedKitSession.open()
        let score = kit.session.score
        score.webView.frame = CGRect(x: 0, y: 0, width: 800, height: 1000)
        layOut(kit.session, left: left)
        score.scorePage = page
        return (kit, PolkaSpokenBars(score: score, player: kit.session.player))
    }

    private func layOut(_ session: PolkaPieceSession, left: Double) {
        page.bars = session.player.barBeats.bars.enumerated().map { index, bar in
            let top = Double(index) * 200
            return ["tick": bar.start, "left": left, "right": left + 100, "top": top, "bottom": top + 50, "line": index]
        }
    }

    func off_testTheBarsAreReadAgainWhenTheSamePagesAreLaidOutAnew() async throws {
        let (kit, spoken) = try await opened(left: 101)
        defer { kit.close() }
        spoken.follow(true)
        await until { !spoken.bars.isEmpty }
        XCTAssertEqual(spoken.bars.map(\.frame.minX), Array(repeating: 101, count: 5), "the five lines in the room")
        XCTAssertEqual(spoken.bars.map(\.number), Array(kit.session.player.barBeats.bars.prefix(5).map(\.number)))

        // The piece's «Вид страницы» arrives after its pages: other places, the same pages in view.
        layOut(kit.session, left: 63)
        kit.session.score.handle(.laid)
        await until { spoken.bars.first?.frame.minX == 63 }
        XCTAssertEqual(spoken.bars.map(\.frame.minX), Array(repeating: 63, count: 5))
        XCTAssertEqual(page.asked, 2, "once for each layout")
    }

    func off_testAScrollMovesTheBarsWithTheNotesAndAsksThePageNothing() async throws {
        let (kit, spoken) = try await opened(left: 63)
        defer { kit.close() }
        spoken.follow(true)
        await until { !spoken.bars.isEmpty }
        kit.session.score.webView.scrollView.contentOffset = CGPoint(x: 0, y: 220)
        XCTAssertEqual(spoken.bars.first?.frame.minY, -20, "the second line, partly above the room")
        XCTAssertEqual(spoken.bars.first?.number, kit.session.player.barBeats.bars[1].number)
        XCTAssertEqual(page.asked, 1)
    }

    func off_testWithVoiceOverOffThereAreNoneAndThePageIsNotAsked() async throws {
        let (kit, spoken) = try await opened(left: 63)
        defer { kit.close() }
        spoken.follow(false)
        kit.session.score.handle(.laid)
        XCTAssertTrue(spoken.bars.isEmpty)
        spoken.follow(true)
        await until { !spoken.bars.isEmpty }
        let asked = page.asked
        spoken.follow(false)
        XCTAssertTrue(spoken.bars.isEmpty)
        kit.session.score.handle(.laid)
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(page.asked, asked)
    }
}
