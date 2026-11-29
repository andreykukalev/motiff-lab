import UIKit
import WebKit
import XCTest

@testable import MotiffLab

/// «Вид страницы» as the baseline of 1.7 names it (docs/ux-baseline.md, VIEW-12, VIEW-13, VIEW-14 and VIEW-16, all
/// provisional): through the score's controller as the page hears it, «Вид страницы»'s model and «Ноты крупнее»'s model
/// over music-core. What the page does with a turn, the half page ahead and a press: the page scenario
/// `score-page-turn`; each rule case by case: PageViewTests and LargerNotesTests.
@MainActor
final class PageViewBaselineTests: XCTestCase {
    /// A landscape iPad's room between the strips, as LargerNotesTests measures it.
    private static let room = CGSize(width: 1162, height: 646)
    private var suite: String!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        suite = "page-view-baseline-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
    }

    /// What the controller tells the page of one `kind` while `act` runs, once `count` have come (each is sent in a task
    /// of its own, in the order asked), with any more that came by then.
    private func told(_ score: ScoreController, _ kind: PageCommand, count: Int = 1, while act: () -> Void) async -> [Any?] {
        let page = RecordingScorePage()
        let arrived = expectation(description: "the page is told \(kind)")
        arrived.expectedFulfillmentCount = count
        var arguments: [Any?] = []
        page.called = { command, argument in
            guard command == kind else { return }
            arguments.append(argument)
            if arguments.count <= count { arrived.fulfill() }
        }
        score.scorePage = page
        act()
        await fulfillment(of: [arrived], timeout: 2)
        return arguments
    }

    /// VIEW-12: a key or a pedal turns the page in «По страницам» only, forward and back, and nothing turns or moves while
    /// a stroke is written; a finger moves the row itself (v1.7.1), with no swipe of Swift's turning it too.
    func testVIEW12AKeyTurnsOnlyWhileThePagesTurnAndNoStrokeIsWritten() async throws {
        let score = ScoreController()
        score.shown = true
        let keys = try XCTUnwrap(score.webView as? TurningWebView).pageKeys
        let turns = await told(score, .turn, count: 2) {
            score.showPageView(PageViewSettings.Shown(turning: .scroll, size: .page))
            XCTAssertFalse(keys.turns(), "«Лентой»: the keys are the web view's")
            score.turn(1)
            score.showPageView(PageViewSettings.Shown(turning: .pages, size: .page))
            XCTAssertTrue(keys.turns())
            keys.turned(PageTurnKey.by(UIKeyCommand.inputPageDown))
            score.ink.hold(true, pencil: true)
            keys.turned(PageTurnKey.by(UIKeyCommand.inputRightArrow))
            XCTAssertFalse(score.webView.scrollView.panGestureRecognizer.isEnabled, "no finger moves the pages under the stroke")
            score.ink.hold(false, pencil: true)
            keys.turned(PageTurnKey.by(UIKeyCommand.inputUpArrow))
        }
        XCTAssertEqual(turns.map { ($0 as? [String: Int])?["by"] }, [1, -1], "Page Down forward, ↑ back, none while writing")
        XCTAssertFalse(score.webView.gestureRecognizers?.contains { $0 is UISwipeGestureRecognizer } ?? false,
                       "the finger moves the row of pages itself (the page scenario score-page-drag)")
    }

    /// VIEW-13: «По страницам», «Страница» upright and «Две рядом» across at first, «Две рядом» only across; each choice
    /// kept on this iPad for the next screen, each shape its own size; the menu's words.
    func testVIEW13TheChoicesAreThisIPadsAndEachShapeKeepsItsSize() {
        let first = PageViewModel(defaults: defaults)
        XCTAssertEqual(PageViewSettings.Turning.allCases, [.pages, .scroll])
        XCTAssertEqual(first.settings.turning, .pages)
        XCTAssertEqual([first.settings.size(landscape: false), first.settings.size(landscape: true)], [.page, .two])
        XCTAssertEqual(PageViewSettings.sizes(landscape: false), [.page, .width], "«Две рядом» only where the window is wider than tall")
        XCTAssertEqual(PageViewSettings.sizes(landscape: true), [.page, .width, .two])

        first.choose(.width, landscape: false)
        first.choose(.two, landscape: false)
        let next = PageViewModel(defaults: defaults)
        XCTAssertEqual(next.settings.size(landscape: false), .width, "kept at once; upright never takes two side by side")
        XCTAssertEqual(next.settings.size(landscape: true), .two, "turned across: its own size")
        next.choose(.scroll)
        next.choose(.pages)
        XCTAssertEqual(PageViewSettings.saved(in: defaults).shown(landscape: false), PageViewSettings.Shown(turning: .pages, size: .width, ahead: false),
                       "back to «По страницам», at the size chosen before")

        let text = UIText(language: "ru")
        XCTAssertEqual(
            ["pageView.title", "pageView.turning", "pageView.pages", "pageView.scroll", "pageView.size", "pageView.size.page",
             "pageView.size.width", "pageView.size.two", "pageView.restore"].map { text[$0] },
            ["Вид страницы", "Листание", "По страницам", "Лентой", "Размер", "Страница", "По ширине", "Две рядом", "Вернуть размер"]
        )
    }

    /// VIEW-14: «Половина страницы заранее» off at first (v1.7.1: a page turns whole), one choice for both shapes, kept
    /// over pages laid out for the screen; no stroke begins where the page says the half is.
    func testVIEW14TheHalfPageAheadIsOffAtFirstOneChoiceForBothShapesAndTakesNoStroke() {
        let model = PageViewModel(defaults: defaults)
        XCTAssertFalse(model.settings.shown(landscape: false).ahead, "off by default (Andrei, 2026-11-29)")
        model.choose(ahead: true)
        XCTAssertTrue(PageViewModel(defaults: defaults).settings.shown(landscape: true).ahead, "on for both shapes, kept")
        XCTAssertEqual(model.settings.shown(landscape: true).onScreenPages(true), PageViewSettings.Shown(turning: .pages, size: .page, ahead: true),
                       "over pages for the screen one page shows whole, and the half may come")
        XCTAssertEqual(UIText(language: "ru")["pageView.ahead"], "Половина страницы заранее")

        let score = ScoreController()
        score.handle(.ahead(CGRect(x: 16, y: 16, width: 620, height: 380)))
        XCTAssertTrue(score.ink.refuses(CGPoint(x: 320, y: 380)), "on the half")
        XCTAssertFalse(score.ink.refuses(CGPoint(x: 320, y: 420)), "below its line, this page's own end")
        score.handle(.ahead(nil))
        XCTAssertFalse(score.ink.refuses(CGPoint(x: 320, y: 380)), "the page whole again")
    }

    /// VIEW-16: «Ноты крупнее» from 100 % with none saved, 10 % a step to 200 % and none past either end, kept in the
    /// project file; above 100 % every bar laid out once on fewer systems a page of the room's shape, made once, and one
    /// page shown whole; the strip's words.
    func testVIEW16LargerNotesStepToTwiceKeptInTheFileAndLaidOutOnceForTheRoom() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let model = LargerNotesModel()
        await model.read(piece)
        XCTAssertEqual(model.answer?.percent, 100, "none saved: the A4 pages")
        let below = await model.step(by: -1, on: piece.id)
        XCTAssertFalse(below, "nothing below 100 %")
        var percents: [Int] = []
        for _ in 1...10 {
            _ = await model.step(by: 1, on: piece.id)
            percents.append(model.answer?.percent ?? 0)
        }
        XCTAssertEqual(percents, Array(stride(from: 110, through: 200, by: 10)))
        let past = await model.step(by: 1, on: piece.id)
        XCTAssertFalse(past, "none past 200 %")

        let file = FileManager.default.temporaryDirectory.appendingPathComponent("larger-\(UUID().uuidString).motiff.json")
        defer { try? FileManager.default.removeItem(at: file) }
        try await ProjectFiles.save(piece: piece.id, to: file)
        let opened = try await OpenPiece.open(fileName: file.lastPathComponent, data: Data(contentsOf: file), language: "ru").get()
        defer { _ = MusicCore.close(piece: opened.id) }
        let reopened = LargerNotesModel()
        await reopened.read(opened)
        XCTAssertEqual(reopened.answer?.percent, 200, "the step is the piece's, in its project file")

        let options = try XCTUnwrap(model.options(page: Self.room, evenBars: false))
        let larger = try await model.engraving(options, of: piece).get()
        func each(_ kind: String, _ pages: [String]) -> [Int] {
            pages.map { $0.components(separatedBy: "class=\"\(kind)\"").count - 1 }
        }
        XCTAssertEqual(each("measure", larger.pages).reduce(0, +), each("measure", piece.pages).reduce(0, +), "every bar, once")
        XCTAssertLessThan(each("system", larger.pages)[0], each("system", piece.pages)[0], "fewer systems a page")
        XCTAssertGreaterThan(larger.pages.count, piece.pages.count, "at 200 %, more pages")
        let shape = try XCTUnwrap(ReferenceEngraving.viewBox(larger.pages[0]))
        XCTAssertEqual(shape.width / shape.height, Double(Self.room.width / Self.room.height), accuracy: 0.002, "the room's shape")
        let again = try await model.engraving(options, of: piece).get()
        XCTAssertEqual(again.pages, larger.pages, "made once for the piece, the step and the orientation")

        let score = ScoreController()
        score.shown = true
        _ = score.largerNotes.showing(options, larger)
        let views = await told(score, .pageView) {
            score.showPageView(PageViewSettings.Shown(turning: .pages, size: .two, ahead: true))
        }
        XCTAssertEqual((views.first as? [String: Any])?["size"] as? String, "page", "«Две рядом» chosen, one page whole meanwhile")
        let text = UIText(language: "ru")
        XCTAssertEqual(text.format("pageView.largerPages", text.format("bar.page", "1", "4")), "с. 1 из 4 · крупно")
        XCTAssertEqual([text["pageView.larger"], text["pageView.sizeLarger"]], ["Ноты крупнее", "При крупных нотах страница по экрану"])
    }
}
