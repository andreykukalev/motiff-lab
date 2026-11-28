import UIKit
import XCTest

@testable import MotiffLab

/// Concert mode as the baseline of 1.7 names it (docs/ux-baseline.md, VIEW-17, provisional): through «Вид страницы»'s
/// model, the cover over the pages and the score's workspace. What the page shows in it: the page scenario
/// `score-page-turn`; each rule case by case: ConcertModeTests.
@MainActor
final class ConcertBaselineTests: XCTestCase {
    private var suite: String!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        suite = "concert-baseline-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
    }

    /// VIEW-17: off at first; chosen, it stays on across pieces and a restart; the corner leaves it on this piece only, the
    /// next piece shows only its pages again, and only the library's label turns it off. Coming on, what was open goes, the
    /// assistant's panel too, and the page is told.
    func testVIEW17ConcertModeStaysOnUntilTheLibrarysLabelTurnsItOff() async {
        let model = PageViewModel(defaults: defaults)
        XCTAssertFalse(model.concertShown, "off at first")
        model.choose(concert: true)
        model.leaveConcert()
        XCTAssertFalse(model.concertShown, "the corner held: «Пюпитр» on this piece")
        XCTAssertTrue(PageViewSettings.saved(in: defaults).concert, "the mode still on: the library shows its label")
        model.pieceClosed()
        XCTAssertTrue(model.concertShown, "the next piece opened shows only its pages")
        let restarted = PageViewModel(defaults: defaults)
        XCTAssertTrue(restarted.concertShown, "and so after a restart")
        restarted.choose(concert: false)
        XCTAssertFalse(PageViewModel(defaults: defaults).settings.concert, "the library's label turned it off")

        let workspace = ScoreWorkspace(piece: OpenPiece(id: 11, title: "Prelude", pages: [], timemap: ""))
        let page = RecordingScorePage()
        let told = expectation(description: "the page is told concert mode")
        var concert: [Bool] = []
        page.called = { command, argument in
            guard command == .concert, let on = (argument as? [String: Any])?["on"] as? Bool else { return }
            concert.append(on)
            told.fulfill()
        }
        workspace.score.scorePage = page
        workspace.score.shown = true
        workspace.change(.open(.contents))
        workspace.assistant.open(wholePiece: true, selection: nil)
        XCTAssertTrue(workspace.panels[.contents])
        workspace.concertChanged(true)
        await fulfillment(of: [told], timeout: 2)
        XCTAssertEqual(concert, [true])
        XCTAssertFalse(PanelState.Panel.allCases.contains { workspace.panels[$0] }, "what was open goes")
        XCTAssertFalse(workspace.assistant.panelOpen)
    }

    /// VIEW-17: «По страницам» a tap on the right half or a swipe turns, «Лентой» a finger scrolls and a tap does nothing;
    /// a finger in the top right corner (64 pt) shows the circle after 0.3 s and leaves once it has filled in 2 s, let go
    /// before nothing happens, and a quick tap there turns forward; the words VoiceOver reads.
    func testVIEW17ATouchOnlyTurnsAndTheCornerHeldTwoSecondsLeaves() {
        let size = CGSize(width: 1194, height: 834)
        let cover = ConcertCoverView(frame: CGRect(origin: .zero, size: size))
        var turned: [Int] = []
        cover.turned = { turned.append($0) }
        cover.swipes.turned(-1)
        XCTAssertTrue(cover.swipes.swipes() && cover.gestureRecognizerShouldBegin(cover.tap), "«По страницам»")
        XCTAssertEqual([10, size.width / 2, size.width - 10].map { ConcertTouch.turn(at: $0, width: size.width) }, [-1, 1, 1],
                       "the left half back, the right half and its corner forward")
        cover.turning = .scroll
        XCTAssertFalse(cover.swipes.swipes() || cover.gestureRecognizerShouldBegin(cover.tap), "«Лентой» a finger only scrolls")
        XCTAssertTrue(cover.proxy.isScrollEnabled)
        XCTAssertEqual(turned, [-1])

        XCTAssertTrue(ConcertTouch.inCorner(CGPoint(x: size.width - 64, y: 64), size: size))
        XCTAssertFalse(ConcertTouch.inCorner(CGPoint(x: size.width - 65, y: 10), size: size), "64 pt wide")
        XCTAssertEqual(cover.hold.minimumPressDuration, 0.3, accuracy: 0.001)
        XCTAssertEqual(DesignTokens.duration("t-concert-exit"), 2, accuracy: 0.001, "the circle fills in 2 s")
        var exits = 0
        cover.exited = { exits += 1 }
        cover.holdBegan()
        XCTAssertNotNil(cover.leaving, "the way out is due once the circle is full")
        cover.holdEnded()
        XCTAssertNil(cover.leaving, "let go before: nothing is due")
        cover.holdFilled()
        XCTAssertEqual(exits, 0, "the hold let go did nothing")
        cover.holdBegan()
        cover.holdFilled()
        XCTAssertEqual(exits, 1, "full: «Пюпитр» on this piece")
        XCTAssertTrue(cover.ring.isHidden)

        let text = UIText(language: "ru")
        XCTAssertEqual(
            ["pageView.concert", "pageView.next", "pageView.previous", "concert.exit"].map { text[$0] },
            ["Концертный режим", "Следующая страница", "Предыдущая страница", "Выйти из концертного режима"]
        )
    }
}
