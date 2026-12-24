import UIKit
import XCTest

@testable import MotiffLab

/// Concert mode, «Игра с листа» (ADR 0036 section 4, spec score-reading §5, v1.7 e-7; brief 4.2.11): only the pages and
/// the player's marks, a touch only turns them. Since the owner's answer 3 of 16 December 2026 (brief 7.22) it is not
/// remembered: a piece opened from the library, and the app opened again, start in the normal view. The edge cases
/// E-concert-1 to 6 (docs/ui-edge-cases.md).
@MainActor
final class ConcertModeTests: XCTestCase {
    private func freshDefaults() -> UserDefaults {
        UserDefaults(suiteName: "concert-\(UUID().uuidString)")!
    }

    /// Brief 4.2.11, 7.22 answer 3: «Режим не запоминается». Off at first, on once chosen, and never kept on the device:
    /// the app opened again is in the normal view, with the rest of «Вид страницы» as it was.
    func off_testSightReadingIsOffAtFirstAndIsNotKeptAcrossARestart() {
        let defaults = freshDefaults()
        let model = PageViewModel(defaults: defaults)
        XCTAssertFalse(model.concert)
        model.choose(.scroll)
        model.choose(concert: true)
        XCTAssertTrue(model.concert, "on once chosen in «Ещё»")
        let again = PageViewModel(defaults: defaults)
        XCTAssertFalse(again.concert, "the app opened again is in the normal view")
        XCTAssertEqual(again.settings.turning, .scroll, "the rest of «Вид страницы» is kept")
        model.choose(concert: false)
        XCTAssertFalse(model.concert, "its exit slider turns it off")
    }

    /// An iPad updated from 1.19, which kept the mode under `motiff.pageView.concert`: the key is not read.
    func off_testTheModeKeptByAnEarlierVersionIsIgnored() {
        let defaults = freshDefaults()
        defaults.set(true, forKey: "motiff.pageView.concert")
        XCTAssertFalse(PageViewModel(defaults: defaults).concert)
    }

    /// Brief 4.2.11: a piece opened from the library starts in the normal view, so the piece giving way to the library or
    /// to another piece (`LibraryModel`'s `pieceLeft`) turns the mode off.
    func off_testThePieceClosedTurnsSightReadingOff() {
        let model = PageViewModel(defaults: freshDefaults())
        model.choose(concert: true)
        model.pieceClosed()
        XCTAssertFalse(model.concert)
        model.pieceClosed()
        XCTAssertFalse(model.concert, "closed in the normal view: as it was")
    }

    /// The page is told concert mode, so it shows only the pages and the player's marks (page-concert.ts).
    func off_testTheScorePageIsToldConcertMode() async {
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

    /// E-sight-3 (kit «Игра с листа: выход сдвигом»): Esc and Cmd+. leave sight-reading in one press, ahead of the web
    /// view's own keys, and are no keys of the notes' while the mode is off.
    func testEscAndCommandPeriodLeaveOnlyWhileSightReading() throws {
        let score = ScoreController()
        let view = try XCTUnwrap(score.webView as? TurningWebView)
        var left = 0
        score.leaving = { [unowned score] in score.concertWanted ? { left += 1 } : nil }
        let own = view.keyCommands?.count ?? 0
        score.showConcert(true)
        let commands = view.keyCommands ?? []
        XCTAssertEqual(commands.count, own + 2)
        XCTAssertEqual(commands.prefix(2).compactMap(\.input), [UIKeyCommand.inputEscape, "."])
        XCTAssertEqual(commands.prefix(2).map(\.modifierFlags), [[], .command])
        XCTAssertTrue(commands.prefix(2).allSatisfy(\.wantsPriorityOverSystemBehavior))
        for command in commands.prefix(2) {
            let action = try XCTUnwrap(command.action)
            _ = view.perform(action, with: command)
        }
        XCTAssertEqual(left, 2, "each leaves")
        score.showConcert(false)
        XCTAssertEqual(view.keyCommands?.count ?? 0, own, "off: Esc and Cmd+. are not the notes' keys")
    }

    /// E-concert-2: the Pencil's double tap and squeeze change nothing in concert mode, the marks shown and not changed.
    func off_testThePencilsGesturesDoNothingInConcertMode() {
        let pdf = PdfController()
        let saved = PenMemory.saved()
        let model = PageViewModel.shared
        defer {
            PenMemory.keep(saved)
            model.choose(concert: false)
        }
        pdf.penOn = false
        model.choose(concert: true)
        pdf.pencilGesture(.eraser, at: nil)
        pdf.pencilGesture(.palette, at: nil)
        XCTAssertFalse(pdf.penOn)
        XCTAssertNil(pdf.pencilPalette)
        model.choose(concert: false)
        pdf.pencilGesture(.palette, at: nil)
        XCTAssertNotNil(pdf.pencilPalette, "concert mode left: the gestures act as before")
    }

    /// E-concert-5, decision 29: a safe area measured with the status bar hidden (a restart straight into concert mode) is
    /// never kept, so «Ноты крупнее» keeps the page of «Пюпитр».
    func off_testNoSafeAreaIsKeptWhileTheStatusBarIsHidden() {
        let screen = CGSize(width: 834, height: 1194)
        XCTAssertNil(ScreenPage.kept(nil, window: screen, screen: screen, landscape: false, insets: 20, statusBarHidden: true))
        XCTAssertEqual(ScreenPage.kept(nil, window: screen, screen: screen, landscape: false, insets: 44), 44)
        XCTAssertEqual(ScreenPage.kept(44, window: screen, screen: screen, landscape: false, insets: 20, statusBarHidden: true), 44,
                       "the one kept stays")
    }
}
