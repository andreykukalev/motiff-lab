import UIKit
import XCTest

@testable import MotiffLab

/// Concert mode (ADR 0036 section 4, spec score-reading §5, v1.7 e-7): kept on this iPad across pieces and a restart, only
/// the pages and the player's marks, a touch only turns them, out of it on the piece by holding the top right corner (the
/// mode stays on for the next, decision 36); the edge cases
/// E-concert-1 to 6 (docs/ui-edge-cases.md).
@MainActor
final class ConcertModeTests: XCTestCase {
    private func freshDefaults() -> UserDefaults {
        UserDefaults(suiteName: "concert-\(UUID().uuidString)")!
    }

    /// Decisions 4 and 5: on this iPad, not in the file or online, and on until the player turns it off, across a restart.
    func testConcertModeIsOffAtFirstAndStaysOnAcrossARestartUntilTurnedOff() {
        let defaults = freshDefaults()
        XCTAssertFalse(PageViewSettings.saved(in: defaults).concert)
        let model = PageViewModel(defaults: defaults)
        model.choose(concert: true)
        XCTAssertTrue(model.settings.concert)
        XCTAssertTrue(PageViewModel(defaults: defaults).settings.concert, "the app opened again, and the next piece, are in it")
        model.choose(concert: false)
        XCTAssertFalse(PageViewModel(defaults: defaults).settings.concert, "the library's label or the corner turned it off")
        XCTAssertEqual(model.settings.turning, .pages, "the rest of «Вид страницы» as it was")
    }

    /// Decision 36: the corner held (or VoiceOver's action) leaves concert mode on this piece only: the mode stays on, the
    /// library shows its label and the next piece opens in it; «Концертный режим» in the menu comes back to it here.
    func testLeavingByTheCornerKeepsConcertModeOnForTheNextPiece() {
        let defaults = freshDefaults()
        let model = PageViewModel(defaults: defaults)
        model.choose(concert: true)
        XCTAssertTrue(model.concertShown)
        model.leaveConcert()
        XCTAssertFalse(model.concertShown, "«Пюпитр» on this piece")
        XCTAssertTrue(model.settings.concert, "the mode stays on")
        XCTAssertTrue(PageViewSettings.saved(in: defaults).concert)
        model.choose(concert: true)
        XCTAssertTrue(model.concertShown, "chosen again in «Вид страницы»: in again here")
        model.leaveConcert()
        model.pieceClosed()
        XCTAssertTrue(model.concertShown, "back in the library: the next piece opens in concert mode")
        model.leaveConcert()
        XCTAssertTrue(PageViewModel(defaults: defaults).concertShown, "the app opened again is in concert mode")
        model.choose(concert: false)
        XCTAssertFalse(model.concertShown)
        XCTAssertFalse(model.settings.concert, "only the library's label turns it off")
    }

    /// Spec §5: in «По страницам» the right half turns forward and the left half back.
    func testATapOnTheRightHalfTurnsForwardAndOnTheLeftHalfBack() {
        XCTAssertEqual(ConcertTouch.turn(at: 10, width: 800), -1)
        XCTAssertEqual(ConcertTouch.turn(at: 399, width: 800), -1)
        XCTAssertEqual(ConcertTouch.turn(at: 400, width: 800), 1)
        XCTAssertEqual(ConcertTouch.turn(at: 790, width: 800), 1)
    }

    /// Spec §5: the way out is the top right corner, a 64 × 64 pt zone (`--concert-corner`).
    func testTheCornerToHoldIsTheTopRight64Points() {
        let size = CGSize(width: 1024, height: 768)
        XCTAssertEqual(CGFloat.ds("concert-corner"), 64)
        XCTAssertTrue(ConcertTouch.inCorner(CGPoint(x: 1000, y: 20), size: size))
        XCTAssertTrue(ConcertTouch.inCorner(CGPoint(x: 960, y: 64), size: size))
        XCTAssertFalse(ConcertTouch.inCorner(CGPoint(x: 959, y: 20), size: size), "left of the zone")
        XCTAssertFalse(ConcertTouch.inCorner(CGPoint(x: 1000, y: 65), size: size), "below it")
        XCTAssertFalse(ConcertTouch.inCorner(CGPoint(x: 20, y: 20), size: size), "the top left corner")
    }

    /// Spec §5: «По страницам» a tap or a swipe turns; «Лентой» a finger only scrolls, and a tap does nothing.
    func testTapsAndSwipesTurnOnlyWhileThePagesTurn() {
        let cover = ConcertCoverView(frame: CGRect(x: 0, y: 0, width: 800, height: 600))
        cover.turning = .pages
        XCTAssertFalse(cover.proxy.isScrollEnabled)
        XCTAssertTrue(cover.swipes.swipes())
        XCTAssertTrue(cover.gestureRecognizerShouldBegin(cover.tap))
        cover.turning = .scroll
        XCTAssertTrue(cover.proxy.isScrollEnabled, "a finger scrolls")
        XCTAssertFalse(cover.swipes.swipes())
        XCTAssertFalse(cover.gestureRecognizerShouldBegin(cover.tap), "a tap does nothing")
        XCTAssertEqual(cover.hold.minimumPressDuration, 0.3, accuracy: 0.001, "the circle shows after 0.3 s")
    }

    /// E-concert-4: «Лентой» the pages scroll by the finger on the cover, never by a touch of their own, and the cover
    /// follows wherever else they move (a render, a turn of the iPad).
    func testInContinuousTheFingerScrollsThePagesThroughTheCover() {
        let cover = ConcertCoverView(frame: CGRect(x: 0, y: 0, width: 300, height: 400))
        let pages = UIScrollView(frame: CGRect(x: 0, y: 0, width: 300, height: 400))
        pages.contentSize = CGSize(width: 300, height: 2000)
        cover.follow(pages)
        XCTAssertEqual(cover.proxy.contentSize, pages.contentSize)
        cover.proxy.contentOffset = CGPoint(x: 0, y: 300)
        XCTAssertEqual(pages.contentOffset.y, 0, "«По страницам» the cover never scrolls the pages")
        cover.turning = .scroll
        cover.proxy.contentOffset = CGPoint(x: 0, y: 500)
        XCTAssertEqual(pages.contentOffset.y, 500)
        pages.contentOffset = CGPoint(x: 0, y: 800)
        XCTAssertEqual(cover.proxy.contentOffset.y, 800)
        pages.contentSize = CGSize(width: 300, height: 3000)
        XCTAssertEqual(cover.proxy.contentSize.height, 3000, "laid out again")
    }

    /// Spec §5, E-concert-3: the circle shows as the hold begins and fills in 2 s; let go earlier, it goes and nothing
    /// happens; full, «Пюпитр» comes back, once.
    func testTheHoldLeavesOnlyOnceTheCircleHasFilled() {
        let cover = ConcertCoverView(frame: CGRect(x: 0, y: 0, width: 800, height: 600))
        var exits = 0
        cover.exited = { exits += 1 }
        XCTAssertTrue(cover.ring.isHidden)
        cover.holdBegan()
        XCTAssertFalse(cover.ring.isHidden)
        XCTAssertNotNil(cover.leaving)
        cover.holdEnded()
        XCTAssertTrue(cover.ring.isHidden)
        XCTAssertNil(cover.leaving)
        cover.holdFilled()
        XCTAssertEqual(exits, 0, "let go before it filled: nothing")
        cover.holdBegan()
        cover.holdFilled()
        XCTAssertEqual(exits, 1)
        XCTAssertTrue(cover.ring.isHidden)
        cover.holdFilled()
        cover.holdEnded()
        XCTAssertEqual(exits, 1, "the finger let go after: nothing more")
        XCTAssertEqual(DesignTokens.duration("t-concert-exit"), 2, accuracy: 0.001)
    }

    /// E-concert-3: a finger held that moves out of the corner is let go, as a release: the circle goes, nothing happens.
    func testAHoldThatMovesOutOfTheCornerIsLetGo() {
        let cover = ConcertCoverView(frame: CGRect(x: 0, y: 0, width: 800, height: 600))
        var exits = 0
        cover.exited = { exits += 1 }
        cover.holdBegan()
        cover.holdMoved(to: CGPoint(x: 780, y: 30))
        XCTAssertNotNil(cover.leaving, "still in the corner")
        XCTAssertFalse(cover.ring.isHidden)
        cover.holdMoved(to: CGPoint(x: 700, y: 30))
        XCTAssertNil(cover.leaving)
        XCTAssertTrue(cover.ring.isHidden)
        cover.holdFilled()
        cover.holdMoved(to: CGPoint(x: 780, y: 30))
        XCTAssertEqual(exits, 0)
    }

    /// The page is told concert mode, so it shows only the pages and the player's marks (page-concert.ts).
    func testTheScorePageIsToldConcertMode() async {
        let score = ScoreController()
        let page = RecordingScorePage()
        let told = expectation(description: "the page is told")
        var on: Bool?
        page.called = { command, argument in
            guard command == .concert else { return }
            on = (argument as? [String: Any])?["on"] as? Bool
            told.fulfill()
        }
        score.scorePage = page
        score.shown = true
        score.showConcert(true)
        await fulfillment(of: [told], timeout: 2)
        XCTAssertEqual(on, true)
        XCTAssertTrue(score.concertWanted, "sent again after every render")
    }

    /// E-concert-1: coming on with the screen open, what the player opened goes and nothing plays; the selection stays.
    func testComingOnPutsAwayWhatThePlayerOpened() {
        let workspace = ScoreWorkspace(piece: OpenPiece(id: 7, title: "Nocturne", pages: [], timemap: ""))
        workspace.change(.open(.insights))
        workspace.assistant.open(wholePiece: true, selection: nil)
        workspace.score.penModel.pencilPalette = PencilPaletteCall(at: nil)
        XCTAssertTrue(workspace.panels[.insights])
        workspace.concertChanged(true)
        XCTAssertFalse(workspace.panels[.insights])
        XCTAssertFalse(workspace.assistant.panelOpen)
        XCTAssertNil(workspace.score.penModel.pencilPalette)
        XCTAssertTrue(workspace.score.concertWanted)
        workspace.concertChanged(false)
        XCTAssertFalse(workspace.score.concertWanted)
    }

    /// Concert mode opens closed notes (v1.18, the plan's «Что не меняется», E-closed-12): only the notes, all of them.
    func testComingOnOpensClosedNotes() {
        let workspace = ScoreWorkspace(piece: OpenPiece(id: 7, title: "Nocturne", pages: [], timemap: ""))
        workspace.closedNotes.close(ScoreSelection(onset: 0, end: 1920, firstBar: 1, lastBar: 1, noteIds: ["n1"]), hands: .both)
        workspace.concertChanged(true)
        XCTAssertNil(workspace.closedNotes.span)
        XCTAssertEqual(workspace.closedNotes.hidden, [])
        workspace.concertChanged(false)
    }

    /// «Жесты» (v1.12) is one of the screen's panels, so concert mode puts it away as it does the others.
    func testComingOnPutsAwayGestures() {
        let workspace = ScoreWorkspace(piece: OpenPiece(id: 7, title: "Nocturne", pages: [], timemap: ""))
        workspace.change(.open(.more))
        workspace.change(.close(.more))
        workspace.change(.open(.gestures))
        XCTAssertTrue(workspace.panels[.gestures], "opened from More as the bar opens it")
        workspace.concertChanged(true)
        XCTAssertFalse(workspace.panels[.gestures])
        workspace.concertChanged(false)
    }

    /// E-concert-2: the Pencil's double tap and squeeze change nothing in concert mode, the marks shown and not changed.
    func testThePencilsGesturesDoNothingInConcertMode() {
        let pdf = PdfController()
        let saved = PenMemory.saved()
        let model = PageViewModel.shared
        let was = model.settings.concert
        defer {
            PenMemory.keep(saved)
            model.choose(concert: was)
        }
        pdf.penOn = false
        model.choose(concert: true)
        pdf.pencilGesture(.eraser, at: nil)
        pdf.pencilGesture(.palette, at: nil)
        XCTAssertFalse(pdf.penOn)
        XCTAssertNil(pdf.pencilPalette)
        model.leaveConcert()
        pdf.pencilGesture(.palette, at: nil)
        XCTAssertNotNil(pdf.pencilPalette, "concert mode left on this piece: «Пюпитр» as before")
    }

    /// E-concert-5, decision 29: a safe area measured with the status bar hidden (a restart straight into concert mode) is
    /// never kept, so «Ноты крупнее» keeps the page of «Пюпитр».
    func testNoSafeAreaIsKeptWhileTheStatusBarIsHidden() {
        let screen = CGSize(width: 834, height: 1194)
        XCTAssertNil(ScreenPage.kept(nil, window: screen, screen: screen, landscape: false, insets: 20, statusBarHidden: true))
        XCTAssertEqual(ScreenPage.kept(nil, window: screen, screen: screen, landscape: false, insets: 44), 44)
        XCTAssertEqual(ScreenPage.kept(44, window: screen, screen: screen, landscape: false, insets: 20, statusBarHidden: true), 44,
                       "the one kept stays")
    }

    /// E-concert-5: the iPad turned in concert mode to an orientation not measured yet: the page is «Пюпитр»'s, from the
    /// other orientation's safe area or the status bar's height, never the window's with the status bar hidden.
    func testAnOrientationNotMeasuredYetKeepsThePageOfTheWorkingMode() {
        XCTAssertEqual(ScreenPage.unkept(other: 44, insets: 20, statusBarHidden: true), 44, "an iPad's safe area is the same both ways")
        XCTAssertEqual(ScreenPage.unkept(other: nil, insets: 20, statusBarHidden: true), 20 + CGFloat.ds("s-6"))
        XCTAssertEqual(ScreenPage.unkept(other: 44, insets: 20, statusBarHidden: false), 20, "the status bar shows: the window's own")
    }
}
