import SwiftUI
import WebKit
import XCTest

@testable import MotiffLab

/// «Вид страницы» (ADR 0036 section 3, spec score-reading §4, v1.7 e-3 and e-5): the choices kept on this iPad for every
/// piece, «По страницам» first, a page in portrait and two side by side in landscape, which portrait never offers, and the
/// half page ahead on.
@MainActor
final class PageViewTests: XCTestCase {
    private func freshDefaults() -> UserDefaults {
        UserDefaults(suiteName: "page-view-\(UUID().uuidString)")!
    }

    func testPagesTurnByDefaultAPageInPortraitAndTwoInLandscape() {
        let settings = PageViewSettings.saved(in: freshDefaults())
        XCTAssertEqual(settings.turning, .pages)
        XCTAssertEqual(settings.shown(landscape: false), PageViewSettings.Shown(turning: .pages, size: .page, ahead: true), "the half page ahead on (spec §4.1)")
        XCTAssertEqual(settings.shown(landscape: true), PageViewSettings.Shown(turning: .pages, size: .two, ahead: true))
        XCTAssertEqual(
            settings.shown(landscape: true).page as NSDictionary, ["turning": "pages", "size": "two", "ahead": true] as NSDictionary,
            "what the score's page is told"
        )
    }

    func testTwoSideBySideAreOfferedOnlyInLandscape() {
        XCTAssertEqual(PageViewSettings.sizes(landscape: true), [.page, .width, .two])
        XCTAssertEqual(PageViewSettings.sizes(landscape: false), [.page, .width])
        let model = PageViewModel(defaults: freshDefaults())
        model.choose(.two, landscape: false)
        XCTAssertEqual(model.settings.portraitSize, .page, "portrait does not take two side by side")
    }

    func testEachChoiceIsKeptOnTheDeviceForEveryPieceAndEachShapeKeepsItsSize() {
        let defaults = freshDefaults()
        let model = PageViewModel(defaults: defaults)
        model.choose(.scroll)
        model.choose(.width, landscape: false)
        model.choose(.page, landscape: true)
        model.choose(ahead: false)
        let kept = PageViewSettings.saved(in: defaults)
        XCTAssertFalse(kept.ahead, "one choice for both shapes")
        XCTAssertFalse(kept.shown(landscape: true).ahead)
        XCTAssertEqual(kept.turning, .scroll)
        XCTAssertEqual(kept.size(landscape: false), .width)
        XCTAssertEqual(kept.size(landscape: true), .page)
        XCTAssertEqual(PageViewModel(defaults: defaults).settings, kept, "the next screen opens with them")
    }

    func testWhatTheDeviceDoesNotKnowIsTheDefault() {
        let defaults = freshDefaults()
        defaults.set("book", forKey: PageViewSettings.turningKey)
        defaults.set("two", forKey: PageViewSettings.sizeKey(landscape: false))
        defaults.set("huge", forKey: PageViewSettings.sizeKey(landscape: true))
        defaults.set("yes", forKey: PageViewSettings.aheadKey)
        XCTAssertEqual(PageViewSettings.saved(in: defaults), PageViewSettings())
    }

    func testTheKeysAndPedalsTurnForwardAndBack() {
        XCTAssertEqual(PageTurnKey.by(UIKeyCommand.inputRightArrow), 1)
        XCTAssertEqual(PageTurnKey.by(UIKeyCommand.inputDownArrow), 1)
        XCTAssertEqual(PageTurnKey.by(UIKeyCommand.inputPageDown), 1)
        XCTAssertEqual(PageTurnKey.by(UIKeyCommand.inputLeftArrow), -1)
        XCTAssertEqual(PageTurnKey.by(UIKeyCommand.inputUpArrow), -1)
        XCTAssertEqual(PageTurnKey.by(UIKeyCommand.inputPageUp), -1)
        XCTAssertEqual(PageTurnKey.by("a"), 0)
    }

    func testTheWebViewTakesTheKeysOnlyWhileThePagesTurn() {
        let view = TurningWebView(frame: .zero, configuration: WKWebViewConfiguration())
        let own = view.keyCommands?.count ?? 0
        view.pageKeys.turns = { true }
        Self.assertPageKeysFirst(view.keyCommands ?? [])
        view.pageKeys.turns = { false }
        XCTAssertEqual(view.keyCommands?.count ?? 0, own, "«Лентой» and Expand: the keys are the web view's")
    }

    /// The page-turn keys come first, ahead of the system's scrolling, and the view keeps none of its own by the same keys
    /// (the PDF's too, PdfPagingTests).
    static func assertPageKeysFirst(_ commands: [UIKeyCommand], file: StaticString = #filePath, line: UInt = #line) {
        let ours = commands.prefix(PageTurnKey.keys.count)
        XCTAssertEqual(ours.compactMap(\.input), PageTurnKey.keys.map(\.input), file: file, line: line)
        XCTAssertTrue(ours.allSatisfy(\.wantsPriorityOverSystemBehavior), "ahead of the view's scrolling", file: file, line: line)
        for key in PageTurnKey.keys {
            let same = commands.filter { $0.input == key.input && $0.modifierFlags.isEmpty }
            XCTAssertEqual(same.count, 1, "no command of the view's own by \(key.input)", file: file, line: line)
        }
    }

    /// PLAY-02, SEL-04: a quick drag of a playhead's or the selection's handle is the handle's, never a turn.
    func testASwipeLeavesTheHandlesToTheirDrag() {
        let score = ScoreController()
        score.ink.handles = { [CGPoint(x: 100, y: 200)] }
        score.ink.heads = { [CGPoint(x: 400, y: 200)] }
        XCTAssertTrue(score.pageTurns.refuses(CGPoint(x: 110, y: 210)), "within the selection handle's 44 pt target")
        XCTAssertTrue(score.pageTurns.refuses(CGPoint(x: 390, y: 200)), "within a playhead's handle")
        XCTAssertFalse(score.pageTurns.refuses(CGPoint(x: 130, y: 200)))
        score.ink.handles = { [] }
        XCTAssertFalse(score.pageTurns.refuses(CGPoint(x: 110, y: 210)), "no handle there now")
    }

    /// #521 10: a palm sliding beside the Pencil while it writes never turns the page under the stroke.
    func testASwipeTurnsNothingWhileAStrokeIsWritten() {
        let score = ScoreController()
        score.showPageView(PageViewSettings.Shown(turning: .pages, size: .page))
        XCTAssertTrue(score.pageTurns.swipes(), "«По страницам», at the chosen size")
        score.ink.hold(true, pencil: true)
        XCTAssertTrue(score.ink.down)
        XCTAssertFalse(score.pageTurns.swipes(), "a stroke is being written")
        score.ink.hold(false, pencil: true)
        XCTAssertTrue(score.pageTurns.swipes(), "the Pencil lifted")
    }

    /// E-score-27: back from the PDF in «По страницам», the view that holds the place kept opens, whatever the row's offset
    /// kept was (from «Лентой», chosen on the PDF meanwhile, it would show the first page); «Лентой» scrolls to its line.
    func testThePlaceKeptOpensItsViewWhileThePagesTurn() async {
        let score = ScoreController()
        let page = RecordingScorePage()
        var asked: [(command: PageCommand, argument: Any?)] = []
        page.called = { command, argument in asked.append((command, argument)) }
        score.scorePage = page
        score.rendered = true
        let place = ViewAnchor(key: 3840, fraction: 0.25)
        score.showPageView(PageViewSettings.Shown(turning: .pages, size: .page))
        await score.showPlace(place, zoom: 1, left: 0)
        XCTAssertEqual(asked.map(\.command), [.reveal], "the page opens the view that holds the bar, the row's offset left alone")
        XCTAssertEqual((asked.first?.argument as? [String: Double])?["start"], 3840)
        asked = []
        score.showPageView(PageViewSettings.Shown(turning: .scroll, size: .page))
        await score.showPlace(place, zoom: 1, left: 0)
        XCTAssertEqual(asked.map(\.command), [.lineAt], "«Лентой»: scrolled to the place's line, as before")
    }

    /// E-score-9, as the PDF (E-pdf-6): no key, pedal or VoiceOver action turns the page while a stroke is written.
    func testNoKeyPedalOrVoiceOverTurnsWhileAStrokeIsWritten() {
        let score = ScoreController()
        score.showPageView(PageViewSettings.Shown(turning: .pages, size: .page))
        XCTAssertTrue(score.turnsNow)
        score.ink.hold(true, pencil: true)
        XCTAssertFalse(score.turnsNow, "a stroke is being written")
        score.ink.hold(false, pencil: true)
        XCTAssertTrue(score.turnsNow)
        score.showPageView(PageViewSettings.Shown(turning: .scroll, size: .page))
        XCTAssertFalse(score.turnsNow, "«Лентой»")
    }

    /// Spec §4.2: while the music plays in «По страницам» a pinch does not change the layout; «Лентой» as before.
    func testThePinchIsHeldOnlyWhileTheMusicPlaysInPages() {
        let score = ScoreController()
        score.showPageView(PageViewSettings.Shown(turning: .pages, size: .page))
        score.playhead(0, playing: true)
        XCTAssertTrue(score.ink.pinchHeld)
        score.playhead(480, playing: false)
        XCTAssertFalse(score.ink.pinchHeld)
        score.playhead(0, playing: true)
        score.showPageView(PageViewSettings.Shown(turning: .scroll, size: .page))
        XCTAssertFalse(score.ink.pinchHeld, "«Лентой» as before")
        score.playhead(960, playing: true)
        XCTAssertFalse(score.ink.pinchHeld)
    }

    /// The pen's input is the pinch's one writer: held by the host, let go again as it was.
    func testThePensInputHoldsThePinchForTheHost() throws {
        let scroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        scroll.minimumZoomScale = 1
        scroll.maximumZoomScale = 3
        let pinch = try XCTUnwrap(scroll.pinchGestureRecognizer, "a scroll view that zooms has a pinch")
        let ink = InkInput()
        ink.attach(to: scroll, pan: scroll.panGestureRecognizer)
        ink.pinchHeld = true
        XCTAssertFalse(pinch.isEnabled)
        ink.pinchHeld = false
        XCTAssertTrue(pinch.isEnabled)
    }

    /// Decision 22: should WebKit take the pinch back as it updates its scroll view during a long play, the next position
    /// the music reports lets it go again while it is held; let go, the pinch is left as it is.
    func testThePinchIsLetGoAgainWhileHeldEachTimeTheHostSaysSo() throws {
        let scroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        scroll.minimumZoomScale = 1
        scroll.maximumZoomScale = 3
        let pinch = try XCTUnwrap(scroll.pinchGestureRecognizer)
        let ink = InkInput()
        ink.attach(to: scroll, pan: scroll.panGestureRecognizer)
        ink.pinchHeld = true
        pinch.isEnabled = true
        ink.pinchHeld = true
        XCTAssertFalse(pinch.isEnabled, "held again")
        ink.pinchHeld = false
        pinch.isEnabled = false
        ink.pinchHeld = false
        XCTAssertFalse(pinch.isEnabled, "not held: nothing written")
    }

    /// E-score-22: no stroke begins on the next page's top half shown over the page, where the page says it is, in the
    /// document's pixels; once it goes, the pen writes there again.
    func testNoStrokeBeginsOnTheHalfPageAhead() {
        let score = ScoreController()
        score.handle(.ahead(CGRect(x: 40, y: 16, width: 700, height: 500)))
        XCTAssertTrue(score.ink.refuses(CGPoint(x: 300, y: 200)))
        XCTAssertFalse(score.ink.refuses(CGPoint(x: 300, y: 700)), "the page's own end")
        score.handle(.ahead(nil))
        XCTAssertFalse(score.ink.refuses(CGPoint(x: 300, y: 200)))
    }
}
