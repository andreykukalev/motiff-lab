import XCTest

@testable import MotiffLab

/// The piece's stretch in view, which the strip of the whole piece frames (kit rules, «Области»; PolkaPieceStrip).
@MainActor
final class PolkaPieceViewTests: XCTestCase {
    /// A page that knows where its pages begin, as `firstTickOn` answers.
    private final class PageStarts: ScorePage {
        var starts: [Int: Double] = [:]
        /// Run once, as the first page's tick is asked for, before it is answered: the pages move while a read waits.
        var moving: (@MainActor () async -> Void)?

        func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
            guard command == .firstTickOn, let page = (argument as? [String: Any])?["page"] as? Int else { return nil }
            if page == 1, let moving {
                self.moving = nil
                await moving()
            }
            return starts[page].map { NSNumber(value: $0) }
        }

        func post(_ command: PageCommand, _ argument: Any) {}
    }

    private func settled(_ session: PolkaPieceSession) async {
        for _ in 0..<50 where session.inView == nil {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    /// The page tells which pages show while it draws them, before a call can reach it: the strip's frame is there from
    /// the first drawing, not only after the first turn.
    func off_testTheStretchInViewIsReadOnceThePagesAreDrawn() async {
        let session = PolkaPieceSession(piece: OpenPiece(id: 9_000_778, title: "None", pages: [], timemap: ""))
        let page = PageStarts()
        page.starts = [1: 0, 3: 46_080]
        session.score.scorePage = page
        session.wire()
        session.score.handle(.pages(first: 1, last: 2, count: 4))
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertNil(session.inView, "nothing can be asked of pages not drawn yet")
        session.score.shown = true
        await settled(session)
        XCTAssertEqual(session.inView, 0.0..<46_080.0)
    }

    /// B2 of the 1.22 screen check: a view changed in «Ещё» passes the pages by on its way to the last one; the read of
    /// the pages passed, answered after the read of the pages it stopped at, does not put the strip's frame back on them.
    func off_testAReadOfPagesThatMovedOnWhileItWaitedIsLeftOut() async {
        let session = PolkaPieceSession(piece: OpenPiece(id: 9_000_779, title: "None", pages: [], timemap: ""))
        let page = PageStarts()
        page.starts = [1: 0, 3: 46_080, 4: 69_120]
        page.moving = {
            session.score.handle(.pages(first: 4, last: 4, count: 4))
            await self.settled(session)
        }
        session.score.scorePage = page
        session.wire()
        session.score.shown = true
        session.score.handle(.pages(first: 1, last: 2, count: 4))
        for _ in 0..<50 where page.moving != nil || session.inView?.lowerBound != 69_120 {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(session.inView?.lowerBound, 69_120, "the frame stays on the page shown, the fourth")
    }

    /// S17 of the 1.22 screen check: sight-reading says the page under the notes in canvas D-01's words («страница 1 из
    /// 5»), the counter over the notes in its own («стр. 1 из 5»); two in a row as the counter says them.
    func off_testSightReadingSaysThePageInItsOwnWords() {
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
