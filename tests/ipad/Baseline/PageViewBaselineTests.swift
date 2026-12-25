import UIKit
import WebKit
import XCTest

@testable import MotiffLab

/// «Вид страницы» as the baseline of 1.7 names it (docs/ux-baseline.md, VIEW-12, VIEW-13, VIEW-14 and VIEW-16, all
/// provisional): through the score's controller as the page hears it, «Вид страницы»'s model and the model of the piece's
/// lines over music-core. What the page does with a turn, the half page ahead and a press: the page scenario
/// `score-page-turn`; each rule case by case: PageViewTests, PieceLinesTests and BarsInLineTests.
@MainActor
final class PageViewBaselineTests: XCTestCase {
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

    /// VIEW-13: «По страницам», «По ширине» at first in both shapes (since 1.28 across too), «Две рядом» only across and one
    /// of the two beside a panel; each choice
    /// kept on this iPad for the next screen, each shape its own size; the menu's words.
    func testVIEW13TheChoicesAreThisIPadsAndEachShapeKeepsItsSize() {
        let first = PageViewModel(defaults: defaults)
        XCTAssertEqual(PageViewSettings.Turning.allCases, [.pages, .scroll])
        XCTAssertEqual(first.settings.turning, .pages)
        XCTAssertEqual([first.settings.size(landscape: false), first.settings.size(landscape: true)], [.width, .width])
        XCTAssertEqual(PageViewSettings.sizes(landscape: false), [.page, .width], "«Две рядом» only where the window is wider than tall")
        XCTAssertEqual(PageViewSettings.sizes(landscape: true), [.page, .width, .two])

        first.choose(.page, landscape: false)
        first.choose(.two, landscape: false)
        first.choose(.two, landscape: true)
        let next = PageViewModel(defaults: defaults)
        XCTAssertEqual(next.settings.size(landscape: false), .page, "kept at once; upright never takes two side by side")
        XCTAssertEqual(next.settings.size(landscape: true), .two, "turned across: its own size")
        XCTAssertEqual([next.settings.shown(landscape: true).size, next.settings.shown(landscape: true, beside: true).size], [.two, .page], "a panel leaves one of the two")
        next.choose(.scroll)
        next.choose(.pages)
        XCTAssertEqual(PageViewSettings.saved(in: defaults).shown(landscape: false), PageViewSettings.Shown(turning: .pages, size: .page, ahead: false),
                       "back to «По страницам», at the size chosen before")
    }

    /// VIEW-14: «Половина страницы заранее» off at first (v1.7.1: a page turns whole), one choice for both shapes, and it comes over
    /// the one page a panel leaves of two; no stroke begins where the page says the half is.
    func testVIEW14TheHalfPageAheadIsOffAtFirstOneChoiceForBothShapesAndTakesNoStroke() {
        let model = PageViewModel(defaults: defaults)
        XCTAssertFalse(model.settings.shown(landscape: false).ahead, "off by default (Andrei, 2026-11-29)")
        model.choose(ahead: true)
        XCTAssertTrue(PageViewModel(defaults: defaults).settings.shown(landscape: true).ahead, "on for both shapes, kept")
        model.choose(.two, landscape: true)
        XCTAssertFalse(model.settings.shown(landscape: true).aheadComes, "not over two side by side")
        XCTAssertTrue(model.settings.shown(landscape: true, beside: true).aheadComes, "one page beside a panel, and the half may come")

        let score = ScoreController()
        score.handle(.ahead(CGRect(x: 16, y: 16, width: 620, height: 380)))
        XCTAssertTrue(score.ink.refuses(CGPoint(x: 320, y: 380)), "on the half")
        XCTAssertFalse(score.ink.refuses(CGPoint(x: 320, y: 420)), "below its line, this page's own end")
        score.handle(.ahead(nil))
        XCTAssertFalse(score.ink.refuses(CGPoint(x: 320, y: 380)), "the page whole again")
    }

    /// VIEW-16: «Тактов в строке» (since 1.28 in place of «Ноты крупнее»): a piece stands on its own lines, «Обычно» at
    /// first; a number gives every line as many bars, kept in the project file with «Ровные» or «Плотные», which moves no bar
    /// to another line; a number at which the notes would run together is not taken.
    func testVIEW16TheBarsInALineAreThePiecesOwnKeptInTheFile() async throws {
        let example = try XCTUnwrap(OpenPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        func lines(_ pages: [String]) -> [Int] {
            pages.flatMap { $0.components(separatedBy: "class=\"system\"").dropFirst().map { $0.components(separatedBy: "class=\"measure\"").count - 1 } }
        }
        let model = PieceLinesModel()
        await model.read(piece)
        XCTAssertEqual(model.chosen, .usual, "none chosen: the app's lines")
        XCTAssertEqual(lines(piece.pages).count, 19, "Für Elise's nineteen")
        let eight = await model.choose(.bars(8), on: piece.id)
        XCTAssertFalse(eight, "eight bars of it run together")
        XCTAssertEqual(model.chosen, .usual)
        let four = await model.choose(.bars(4), on: piece.id)
        XCTAssertTrue(four)
        let even = try await MusicCore.run { Engraver.engrave(piece: piece.id, title: piece.title) }.get()
        XCTAssertEqual(Set(lines(even.pages).dropFirst().dropLast()), [4], "the first has the pickup too, the last what is left")
        XCTAssertEqual(lines(even.pages).reduce(0, +), lines(piece.pages).reduce(0, +), "every bar, once")
        let dense = await model.choose(.dense, on: piece.id)
        XCTAssertTrue(dense)

        let file = FileManager.default.temporaryDirectory.appendingPathComponent("lines-\(UUID().uuidString).motiff.json")
        defer { try? FileManager.default.removeItem(at: file) }
        try await ProjectFiles.save(piece: piece.id, to: file)
        let opened = try await OpenPiece.open(fileName: file.lastPathComponent, data: Data(contentsOf: file), language: "ru").get()
        defer { _ = MusicCore.close(piece: opened.id) }
        let reopened = PieceLinesModel()
        await reopened.read(opened)
        XCTAssertEqual(reopened.chosen, .bars(4), "the lines are the piece's, in its project file")
        XCTAssertEqual(reopened.answer?.spacing, .dense)
        XCTAssertEqual(lines(opened.pages), lines(even.pages), "«Плотные» moves no bar to another line")
    }
}
