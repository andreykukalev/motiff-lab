import SwiftUI
import WebKit
import XCTest

@testable import MotiffLab

/// «Вид страницы» (ADR 0036 section 3, spec score-reading §4, v1.7 e-3 and e-5): the choices kept on this iPad for every
/// piece, «По страницам» first, a page across the width, two side by side only in landscape, and the
/// half page ahead off (v1.7.1: a page turns whole).
@MainActor
final class PageViewTests: XCTestCase {
    private func freshDefaults() -> UserDefaults {
        UserDefaults(suiteName: "page-view-\(UUID().uuidString)")!
    }

    func testPagesTurnByDefaultAcrossTheWidthBothWays() {
        let settings = PageViewSettings.saved(in: freshDefaults())
        XCTAssertEqual(settings.turning, .pages)
        XCTAssertEqual(settings.shown(landscape: false), PageViewSettings.Shown(turning: .pages, size: .width, ahead: false),
                       "upright the notes take the screen's width (the kit «Полка»); the half page ahead off (Andrei, 2026-11-29)")
        XCTAssertEqual(settings.shown(landscape: true), PageViewSettings.Shown(turning: .pages, size: .width, ahead: false))
        XCTAssertEqual(
            settings.shown(landscape: true).page as NSDictionary, ["turning": "pages", "size": "width", "ahead": false] as NSDictionary,
            "what the score's page is told"
        )
    }

    func testTwoSideBySideAreOfferedOnlyInLandscape() {
        XCTAssertEqual(PageViewSettings.sizes(landscape: true), [.page, .width, .two])
        XCTAssertEqual(PageViewSettings.sizes(landscape: false), [.page, .width])
        let model = PageViewModel(defaults: freshDefaults())
        model.choose(.two, landscape: false)
        XCTAssertEqual(model.settings.portraitSize, .width, "portrait does not take two side by side")
    }

    /// Answer 7 of 1.20: a half page ahead comes only while the pages turn one to a view, at «Целиком» and «По ширине»
    /// (and «Две рядом» beside a panel, which leaves one); «Ещё» hides its switch elsewhere.
    func testTheHalfPageComesOnlyWithOnePageToAViewTurned() {
        typealias Shown = PageViewSettings.Shown
        XCTAssertTrue(Shown(turning: .pages, size: .page).aheadComes)
        XCTAssertTrue(Shown(turning: .pages, size: .width).aheadComes)
        XCTAssertFalse(Shown(turning: .pages, size: .two).aheadComes, "not two side by side")
        XCTAssertFalse(Shown(turning: .scroll, size: .page).aheadComes, "not while the piece scrolls")
        let two = PageViewSettings(landscapeSize: .two, ahead: true)
        XCTAssertEqual(two.shown(landscape: true), Shown(turning: .pages, size: .two, ahead: true))
        XCTAssertEqual(two.shown(landscape: true, beside: true), Shown(turning: .pages, size: .page, ahead: true), "a panel leaves one page")
        XCTAssertEqual(PageViewSettings().shown(landscape: true, beside: true).size, .width, "across the width beside a panel too")
        XCTAssertEqual(PageViewSettings(turning: .scroll).shown(landscape: true).size, .page, "«Лентой» has no size of its own to choose")
        XCTAssertEqual(PageViewSettings(turning: .scroll).shown(landscape: true, atSight: true), Shown(turning: .pages, size: .width, ahead: false),
                       "sight-reading turns the pages at the size kept for them")
    }

    func testEachChoiceIsKeptOnTheDeviceForEveryPieceAndEachShapeKeepsItsSize() {
        let defaults = freshDefaults()
        let model = PageViewModel(defaults: defaults)
        model.choose(.scroll)
        model.choose(.page, landscape: false)
        model.choose(.page, landscape: true)
        model.choose(ahead: false)
        let kept = PageViewSettings.saved(in: defaults)
        XCTAssertFalse(kept.ahead, "one choice for both shapes")
        XCTAssertFalse(kept.shown(landscape: true).ahead)
        XCTAssertEqual(kept.turning, .scroll)
        XCTAssertEqual(kept.size(landscape: false), .page)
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

    /// Version 2.0 (ADR 0041): the sizes 1.19 kept were chosen in its «Вид страницы», which «Полка» does not have; an iPad
    /// updated from it opens at «Полка»'s sizes, not at a size nothing on the screen can change.
    func testTheSizesKeptByTheOldInterfaceAreNotRead() {
        let defaults = freshDefaults()
        defaults.set("page", forKey: "motiff.pageView.size.portrait")
        defaults.set("two", forKey: "motiff.pageView.size.landscape")
        let settings = PageViewSettings.saved(in: defaults)
        XCTAssertEqual([settings.size(landscape: false), settings.size(landscape: true)], [.width, .width])
    }

    /// v1.7.1: 1.7 kept the half page ahead «on» with every other choice; an iPad updated from it turns whole pages too,
    /// until the player turns the half on again, which is kept.
    func testTheHalfPageAheadKeptBy17IsNotRead() {
        let defaults = freshDefaults()
        defaults.set(true, forKey: "motiff.pageView.ahead")
        XCTAssertFalse(PageViewSettings.saved(in: defaults).ahead)
        PageViewModel(defaults: defaults).choose(ahead: true)
        XCTAssertTrue(PageViewSettings.saved(in: defaults).ahead)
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
        XCTAssertEqual(view.keyCommands?.count ?? 0, own, "«Лентой»: the keys are the web view's")
    }

    /// Space plays and stops over the notes (kit rules, «Зоны касания и жесты»; answer 5 of 18.12), ahead of WebKit's
    /// scrolling by it; not where no screen plays them, nor under a recording's screen, nor in sight-reading.
    func testSpacePlaysOnlyWhereTheNotesPlay() throws {
        let score = ScoreController()
        let view = try XCTUnwrap(score.webView as? TurningWebView)
        let space = { view.keyCommands?.first { $0.input == " " && $0.modifierFlags.isEmpty } }
        XCTAssertNil(space(), "no screen plays the notes: Space is the web view's")
        var played = 0
        score.playPressed = { played += 1 }
        let command = try XCTUnwrap(space())
        XCTAssertTrue(command.wantsPriorityOverSystemBehavior, "ahead of the page's scrolling")
        let action = try XCTUnwrap(command.action)
        _ = view.perform(action, with: command)
        XCTAssertEqual(played, 1)
        score.cover = .recording
        XCTAssertNil(space(), "under a recording's screen")
        score.cover = nil
        score.showConcert(true)
        XCTAssertNil(space(), "sight-reading turns the pages only")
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

    /// v1.7.1 (Andrei, 2026-11-29): on the notes a finger moves the row of pages itself, the page whole under it
    /// (ipad-page/page-turning.ts), so no swipe of Swift's turns them as well; a drag that starts across stays across.
    func testAFingerMovesTheNotesRowItselfAndNoSwipeTurnsIt() {
        let score = ScoreController()
        XCTAssertFalse(score.webView.gestureRecognizers?.contains { $0 is UISwipeGestureRecognizer } ?? false, "no swipe over the notes")
        XCTAssertTrue(score.webView.gestureRecognizers?.contains { ($0 as? UITapGestureRecognizer)?.numberOfTouchesRequired == 2 } ?? false,
                      "two fingers tapped twice still bring the size back")
        score.showPageView(PageViewSettings.Shown(turning: .pages, size: .page))
        XCTAssertTrue(score.webView.scrollView.isDirectionalLockEnabled)
        score.showPageView(PageViewSettings.Shown(turning: .scroll, size: .page))
        XCTAssertFalse(score.webView.scrollView.isDirectionalLockEnabled, "«Лентой» as before")
    }

    /// E-score-27: back from the PDF in «По страницам», the view that holds the place kept opens, whatever the row's offset
    /// kept was (from «Лентой», chosen on the PDF meanwhile, it would show the first page); «Лентой» scrolls to its line.
    func testThePlaceKeptOpensItsViewWhileThePagesTurn() async {
        let score = ScoreController()
        let page = RecordingScorePage()
        var asked: [(command: PageCommand, argument: Any?)] = []
        // «Вид страницы» itself is told in its own time.
        page.called = { command, argument in if command != .pageView { asked.append((command, argument)) } }
        score.scorePage = page
        score.shown = true
        let place = ViewAnchor(key: 3840, fraction: 0.25)
        score.showPageView(PageViewSettings.Shown(turning: .pages, size: .page))
        await score.showPlace(place, zoom: 1, left: 0)
        XCTAssertEqual(asked.map(\.command), [.standAt], "the page opens the view that holds the bar, the row's offset left alone")
        XCTAssertEqual(asked.first?.argument as? [String: Double], place.page)
        asked = []
        score.showPageView(PageViewSettings.Shown(turning: .scroll, size: .page))
        await score.showPlace(place, zoom: 1, left: 0)
        XCTAssertEqual(asked.map(\.command), [.lineAt], "«Лентой»: scrolled to the place's line, as before")
    }

    /// #1229: the page is told «Вид страницы» before the pages come, so it lays them out once.
    func testThePageKnowsItsViewBeforeThePagesCome() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru").get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let score = ScoreController()
        let page = RecordingScorePage()
        var asked: [PageCommand] = []
        page.called = { command, _ in asked.append(command) }
        score.scorePage = page
        score.showPageView(PageViewSettings.Shown(turning: .pages, size: .two))
        score.show(piece)
        await score.render()
        let pages = try XCTUnwrap(asked.firstIndex(of: .show))
        XCTAssertTrue(asked[..<pages].contains(.pageView))
        XCTAssertTrue(asked[pages...].contains(.pageView), "and once more after them, to bring its view into the room")
    }

    /// #1500: the notes engraved again go from what is seen to where they stand, once every mark is there, and the page brings
    /// the place back; the first pages of a piece come at once. Where the page moves nothing (zoomed in), the app brings it back.
    func testNotesDrawnAgainGoToTheirPlaceOnceTheirMarksAreThere() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru").get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let score = ScoreController()
        let page = RecordingScorePage()
        var asked: [(command: PageCommand, argument: Any?)] = []
        page.called = { command, argument in asked.append((command, argument)) }
        score.scorePage = page
        score.showPageView(PageViewSettings.Shown(turning: .pages, size: .width))
        let moves = { (asked.first { $0.command == .show }?.argument as? [String: Any])?["moves"] as? Bool }
        score.show(piece)
        await score.render()
        XCTAssertEqual(moves(), false, "the first pages come at once")
        let place = ViewAnchor(key: 3840, fraction: 0.25)
        for moved in [true, false] {
            asked = []
            page.answer = moved
            await score.render(at: (place: place, zoom: 1, left: 0))
            XCTAssertEqual(moves(), true, "from what is seen")
            let commands = asked.map(\.command)
            let arrives = try XCTUnwrap(asked.firstIndex { $0.command == .arriveLines && $0.argument as? [String: Double] == place.page })
            XCTAssertTrue(commands[..<arrives].contains(.bookmarks), "after the marks")
            XCTAssertEqual(commands[arrives...].contains(.standAt), !moved)
        }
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

    /// E-recscreen-24: while another screen of the piece covers the notes (a recording's), their page takes no key and
    /// no key, pedal or VoiceOver action turns it, whoever asks it to take the keys meanwhile (a render's end, a field
    /// that let the keyboard go and «Вид страницы» told again all ask `focusPage`); shown again, it takes and turns.
    func testACoveredPageTakesNoKeysAndTurnsNothingUntilTheNotesShowAgain() {
        let score = ScoreController()
        score.scorePage = RecordingScorePage()
        score.shown = true
        score.showPageView(PageViewSettings.Shown(turning: .pages, size: .page))
        XCTAssertTrue(score.takesKeys)
        XCTAssertTrue(score.turnsNow)
        score.cover = .recording
        XCTAssertFalse(score.takesKeys, "covered: the page is asked in vain")
        XCTAssertFalse(score.turnsNow, "no pedal turns a page nobody sees")
        score.cover = nil
        XCTAssertTrue(score.takesKeys, "the notes show again")
        XCTAssertTrue(score.turnsNow)
        score.showPageView(PageViewSettings.Shown(turning: .scroll, size: .page))
        XCTAssertFalse(score.takesKeys, "«Лентой»: the keys are the web view's own, as before")
    }

    /// «Пробел — играть и остановить» in every view (kit, gesture table): in «Лентой» the page takes the keys when a
    /// screen plays the notes by Space, so Space plays before the musician first touches the notes; covered, it does not.
    func testInScrollTheNotesTakeTheKeysForSpaceWhenAScreenPlaysThem() {
        let score = ScoreController()
        score.scorePage = RecordingScorePage()
        score.shown = true
        score.showPageView(PageViewSettings.Shown(turning: .scroll, size: .page))
        XCTAssertFalse(score.takesKeys, "no screen plays the notes by Space")
        score.playPressed = {}
        XCTAssertTrue(score.takesKeys, "«Лентой» with Space playing")
        XCTAssertFalse(score.turnsNow, "no key turns a page in «Лентой»")
        score.cover = .recording
        XCTAssertFalse(score.takesKeys, "covered")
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
