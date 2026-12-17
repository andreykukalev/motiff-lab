import XCTest

@testable import MotiffLab

/// The piece's stretch in view, which the strip of the whole piece frames (kit rules, «Области»; PolkaPieceStrip).
@MainActor
final class PolkaPieceViewTests: XCTestCase {
    /// A page that knows where its pages begin, as `firstTickOn` answers.
    private final class PageStarts: ScorePage {
        var starts: [Int: Double] = [:]

        func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
            guard command == .firstTickOn, let page = (argument as? [String: Any])?["page"] as? Int else { return nil }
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
    func testTheStretchInViewIsReadOnceThePagesAreDrawn() async {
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
}
