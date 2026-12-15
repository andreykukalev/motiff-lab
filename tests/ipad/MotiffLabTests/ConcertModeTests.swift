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
}
