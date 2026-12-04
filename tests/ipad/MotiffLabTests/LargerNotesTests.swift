import CoreGraphics
import XCTest

@testable import MotiffLab

/// «Ноты крупнее» on the Notes view (spec score-reading §4.3, ADR 0036 section 3, v1.7 e-6): the step the project keeps,
/// the page of the screen's shape the notes are laid out on, and the layout, the same for the same options and kept.
/// Where a pencil mark lands on the layout for the screen: tests/shared/score-geometry.test.mjs.
@MainActor
final class LargerNotesTests: XCTestCase {
    /// An 11-inch iPad in landscape: the safe area (44 pt) and the strips (112 pt) take 156 points of its height.
    private static let screen = CGSize(width: 834, height: 1194)
    private static let room = CGSize(width: 1162, height: 646)

    private func options(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    /// The A4 page's options but its size: as high as A4's ÷ the percent, as wide as the room's shape makes it.
    func testTheLayoutForTheScreenIsTheA4OptionsOnAPageOfTheRoomsShape() throws {
        let larger = try options(Engraver.larger(percent: 170, page: Self.room, evenBars: false))
        let a4 = try options(Engraver.a4(evenBars: false))
        XCTAssertEqual((larger["pageHeight"] as? NSNumber)?.intValue, 1747, "2970 ÷ 1.7")
        XCTAssertEqual((larger["pageWidth"] as? NSNumber)?.intValue, 3142, "1747 × 1162 ÷ 646")
        XCTAssertEqual(Set(larger.keys), Set(a4.keys))
        for key in a4.keys where key != "pageWidth" && key != "pageHeight" {
            XCTAssertEqual(larger[key] as? NSObject, a4[key] as? NSObject, key)
        }
        XCTAssertEqual((try options(Engraver.larger(percent: 200, page: Self.room, evenBars: false))["pageHeight"] as? NSNumber)?.intValue, 1485)
        let even = try options(Engraver.larger(percent: 170, page: Self.room, evenBars: true))
        XCTAssertEqual((even["spacingNonLinear"] as? NSNumber)?.doubleValue, 0.9, "even bars stay even")
        XCTAssertEqual(Engraver.larger(percent: 170, page: Self.room, evenBars: false), Engraver.larger(percent: 170, page: Self.room, evenBars: false),
                       "the same options are the same text, so a layout made is found again (the lead's decision 2)")
    }

    /// The page is the screen's, not the window's (E-score-15): the screen either way round, less the safe area (24 pt
    /// above, 20 below) and the strips' fixed 112 pt (`DockedStrip.heights`), gives the same page for an orientation; no
    /// room, no page.
    func testThePageIsTheScreensRoomForTheOrientation() {
        let turned = CGSize(width: Self.screen.height, height: Self.screen.width)
        XCTAssertEqual(DockedStrip.heights, 112, "52 pt above, 60 below")
        XCTAssertEqual(ScreenPage.size(screen: Self.screen, landscape: true, safeArea: 44, strips: 112), Self.room)
        XCTAssertEqual(ScreenPage.size(screen: turned, landscape: true, safeArea: 44, strips: 112), Self.room)
        XCTAssertEqual(ScreenPage.size(screen: Self.screen, landscape: false, safeArea: 44, strips: 112), CGSize(width: 802, height: 1006))
        XCTAssertEqual(ScreenPage.size(screen: CGSize(width: 834.4, height: 1194), landscape: false, safeArea: 44, strips: 112)?.width, 802, "whole points")
        XCTAssertNil(ScreenPage.size(screen: Self.screen, landscape: true, safeArea: 44, strips: 900))
    }

    /// A narrow window (Split View, Stage Manager) takes the screen's safe area, not its own: the first window as tall as
    /// the screen tells it, for good, so a status bar hidden later (concert mode) changes nothing; a shorter window, with
    /// insets of its own, uses the one kept, so its page is the full screen's (E-score-15). Before any window as tall as
    /// the screen (a launch straight into Stage Manager or Slide Over), nothing is kept and the window's own are used.
    func testANarrowWindowHasTheFullScreensPage() {
        let landscapeScreen = CGSize(width: 1194, height: 834)
        XCTAssertEqual(ScreenPage.kept(nil, window: landscapeScreen, screen: Self.screen, landscape: true, insets: 44), 44, "the full screen's insets")
        XCTAssertEqual(ScreenPage.kept(44, window: landscapeScreen, screen: Self.screen, landscape: true, insets: 20), 44,
                       "the first measure stays: the status bar hidden later lays nothing out again")
        XCTAssertEqual(ScreenPage.kept(nil, window: CGSize(width: 597, height: 834), screen: Self.screen, landscape: true, insets: 44), 44,
                       "Split View is as tall as the screen")
        XCTAssertNil(ScreenPage.kept(nil, window: CGSize(width: 900, height: 700), screen: Self.screen, landscape: true, insets: 0),
                     "a Stage Manager window tells nothing")
        XCTAssertEqual(ScreenPage.kept(44, window: CGSize(width: 900, height: 700), screen: Self.screen, landscape: true, insets: 0), 44)
        XCTAssertEqual(ScreenPage.size(screen: Self.screen, landscape: true, safeArea: 44, strips: 112), Self.room, "and so the full screen's page")
        XCTAssertEqual(ScreenPage.kept(nil, window: CGSize(width: 320, height: 1194), screen: Self.screen, landscape: false, insets: 44), 44,
                       "a slim window on a portrait iPad is as tall as it")
    }

    /// The orientation is the scene's, whatever the window's shape (a Split View half on a landscape iPad is taller than
    /// wide, yet the page is the landscape one); the window's shape only when the scene does not know it.
    func testTheOrientationIsTheScenesElseTheWindowsShape() {
        let half = CGSize(width: 597, height: 834)
        XCTAssertTrue(ScreenPage.isLandscape(.landscapeLeft, window: half))
        XCTAssertTrue(ScreenPage.isLandscape(.landscapeRight, window: half))
        XCTAssertFalse(ScreenPage.isLandscape(.portrait, window: CGSize(width: 1194, height: 834)))
        XCTAssertTrue(ScreenPage.isLandscape(.unknown, window: CGSize(width: 1194, height: 834)))
        XCTAssertFalse(ScreenPage.isLandscape(.unknown, window: half))
    }

    /// Over pages of the room's shape the page is told one page whole, whatever size was chosen (E-score-19).
    func testOverPagesForTheScreenAPageShowsWhole() {
        let two = PageViewSettings.Shown(turning: .pages, size: .two)
        XCTAssertEqual(two.onScreenPages(true), PageViewSettings.Shown(turning: .pages, size: .page))
        XCTAssertEqual(two.onScreenPages(false), two)
        let scrolled = PageViewSettings.Shown(turning: .scroll, size: .width)
        XCTAssertEqual(scrolled.onScreenPages(true), PageViewSettings.Shown(turning: .scroll, size: .page))
    }

    /// The strip names the layout for the screen beside its own page numbers (spec §4.3), in Russian and English.
    func testTheStripSaysThePagesAreLarger() {
        for (language, said) in [("ru", "с. 1 из 4 · крупно"), ("en", "p. 1 of 4 · larger")] {
            let text = UIText(language: language)
            XCTAssertEqual(text.format("pageView.largerPages", text.format("bar.page", "1", "4")), said)
        }
    }

    /// The facade's answers as data (tests/contracts/facade-answers/marks.json): the step, its percent and the last step.
    func testTheStepsAnswersDecode() throws {
        let read = try XCTUnwrap(FacadeAnswerFixturesTests.answers("marks", call: "largerNotes").first)
        XCTAssertEqual(FacadeAnswer.decode(LargerNotesAnswer.self, read.text, of: "largerNotes"), LargerNotesAnswer(step: 0, percent: 100, maxStep: 10),
                       "a piece with no step saved opens at 100 %, on the A4 pages")
        let set = try XCTUnwrap(FacadeAnswerFixturesTests.answers("marks", call: "largerNotes.set").first)
        XCTAssertEqual(set.request?["step"] as? Int, 7)
        XCTAssertEqual(FacadeAnswer.decode(LargerNotesAnswer.self, set.text, of: "largerNotes.set"), LargerNotesAnswer(step: 7, percent: 170, maxStep: 10))
    }

    /// The A4 pages at step 0, before the room is known and on notes only shown over the piece; at a step, the layout for
    /// the room, numbered anew each time it changes so the strip says «крупно» and the Contents' pages follow.
    func testTheStepChoosesTheLayoutAndAPieceWithNoneShowsTheA4Pages() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let model = LargerNotesModel()
        await model.read(piece)
        XCTAssertEqual(model.answer?.step, 0, "no step saved")
        XCTAssertNil(model.options(page: Self.room, evenBars: false), "step 0: the A4 pages")

        let less = await model.step(by: -1, on: piece.id)
        XCTAssertFalse(less, "nothing below 100 %")
        let set = await model.step(by: 7, on: piece.id)
        XCTAssertTrue(set)
        XCTAssertEqual(model.answer, LargerNotesAnswer(step: 7, percent: 170, maxStep: 10))
        XCTAssertEqual(model.options(page: Self.room, evenBars: false), Engraver.larger(percent: 170, page: Self.room, evenBars: false))
        XCTAssertNil(model.options(page: nil, evenBars: false), "no room known yet: the A4 pages")

        // Pressed twice before music-core answers the first: both count (E-score-18).
        async let first = model.step(by: 1, on: piece.id)
        async let second = model.step(by: 1, on: piece.id)
        let pressed = await [first, second]
        XCTAssertEqual(pressed, [true, true])
        XCTAssertEqual(model.answer?.step, 9)
        let past = await model.step(by: 5, on: piece.id)
        XCTAssertTrue(past)
        XCTAssertEqual(model.answer, LargerNotesAnswer(step: 10, percent: 200, maxStep: 10), "no step past the last")
        let more = await model.step(by: 1, on: piece.id)
        XCTAssertFalse(more)
        let kept = await PieceCore(piece: piece.id).largerNotes().value
        XCTAssertEqual(kept?.step, 10, "the project keeps it")

        let a4 = Engraving(pages: piece.pages, timemap: piece.timemap)
        let larger = Engraving(pages: ["<svg/>"], timemap: "[]")
        XCTAssertFalse(model.showing(nil, a4).changed, "the A4 pages, as before")
        let laidOut = model.showing(model.options(page: Self.room, evenBars: false), larger)
        XCTAssertTrue(laidOut.changed)
        XCTAssertTrue(laidOut.screen)
        let numbered = model.layout
        XCTAssertNotEqual(numbered, 0)
        XCTAssertNotNil(model.shown, "the one fact the menu and the page read")
        XCTAssertFalse(model.showing(model.options(page: Self.room, evenBars: false), larger).changed, "the same layout shown again")
        XCTAssertEqual(model.layout, numbered)
        XCTAssertTrue(model.showing(Engraver.larger(percent: 200, page: CGSize(width: 802, height: 1006), evenBars: false), larger).changed)
        XCTAssertNotEqual(model.layout, numbered, "a turn of the iPad is a layout of its own")
        XCTAssertFalse(model.showing(nil, a4).screen)
        XCTAssertEqual(model.layout, 0)
        XCTAssertNil(model.shown)

        // Notes shown over the piece (other versions, drafts) open on a screen of their own, with a controller and a
        // model of their own (`ScoreScreenSources.shownViewScreen`): no step, so no row (`largerNotesChoice` is nil), the
        // A4 pages and no «крупно»; the piece's own model under them keeps its layout for when they go (lead decision 27).
        _ = model.showing(model.options(page: Self.room, evenBars: false), larger)
        let underneath = model.layout
        var shown = piece
        shown.shownOnly = true
        let over = LargerNotesModel()
        await over.read(shown)
        XCTAssertNil(over.answer, "notes shown over the piece have no step of their own")
        XCTAssertNil(over.options(page: Self.room, evenBars: false), "the A4 pages")
        XCTAssertFalse(over.showing(nil, a4).screen)
        XCTAssertEqual(over.layout, 0, "the strip says nothing «крупно»")
        XCTAssertEqual(model.layout, underneath, "the piece's layout is still there when the view over it goes")
        XCTAssertEqual(model.options(page: Self.room, evenBars: false), model.shown)

        model.open()
        await model.read(shown)
        XCTAssertNil(model.answer, "read for notes shown only: none")
    }

    /// Where a render lands (E-score-17): a new layout on the place kept as it changed, used up then; the piece's opening
    /// place on its first render only; a render of the same layout again (the second of two coalesced) nowhere, so the
    /// page stays where the player is and never jumps back to where the piece opened.
    func testARenderLandsOnTheKeptPlaceOnceAndOnTheOpeningOnlyAtFirst() {
        let model = LargerNotesModel()
        XCTAssertEqual(model.takeLanding(newLayout: false, firstRender: true, opening: 960), 960, "the PDF's page, as the piece first shows")
        XCTAssertNil(model.takeLanding(newLayout: false, firstRender: false, opening: 960), "a new appearance: where the player is")
        model.landing = 4800
        XCTAssertEqual(model.takeLanding(newLayout: true, firstRender: false, opening: 960), 4800, "step 2 shown while the first render ran")
        XCTAssertNil(model.takeLanding(newLayout: false, firstRender: false, opening: 960), "the second render: the same layout, no jump back")
        XCTAssertNil(model.landing, "used up")
        model.landing = 4800
        XCTAssertNil(model.takeLanding(newLayout: false, firstRender: false, opening: 960), "kept for the layout it was taken for")
        XCTAssertEqual(model.takeLanding(newLayout: true, firstRender: true, opening: 960), 4800)
        XCTAssertEqual(model.takeLanding(newLayout: true, firstRender: true, opening: 960), 960, "opened at a step: where it opens")
    }

    /// Options that cannot be laid out are remembered until the notes change, so a render does not try them again and
    /// say why each time.
    func testALayoutThatFailedIsNotTriedAgainUntilTheNotesChange() async throws {
        let model = LargerNotesModel()
        let gone = OpenPiece(id: 9999, title: "None", pages: [], timemap: "[]")
        let options = Engraver.larger(percent: 170, page: Self.room, evenBars: false)
        guard case .failure = await model.engraving(options, of: gone) else { return XCTFail("no piece 9999 to lay out") }
        XCTAssertTrue(model.hasFailed(options))
        model.forgetLayouts()
        XCTAssertFalse(model.hasFailed(options))
    }

    /// A layout that failed with a fingering suggestion's digits is kept failed by them, like the layouts, so the plain
    /// layout is still tried (v1.10).
    func testAFailureIsKeptByTheFingersToo() async {
        let model = LargerNotesModel()
        let gone = OpenPiece(id: 9999, title: "None", pages: [], timemap: "[]")
        let options = Engraver.a4(evenBars: false)
        let fingers = [FingerPick(noteId: "n_1", finger: 2)]
        guard case .failure = await model.engraving(options, of: gone, semitones: 3, fingers: fingers) else { return XCTFail("no piece 9999") }
        XCTAssertTrue(model.hasFailed(options, semitones: 3, fingers: fingers))
        XCTAssertFalse(model.hasFailed(options, semitones: 3), "the same key without the suggestion is tried")
        XCTAssertFalse(model.hasFailed(options))
    }

    /// A layout made while the notes changed (the layouts forgotten meanwhile) is for the notes as they were: not kept, so
    /// it is never shown again from the layouts kept (v1.10 review).
    func testALayoutMadeWhileTheNotesChangedIsNotKept() async {
        let model = LargerNotesModel()
        let gone = OpenPiece(id: 9999, title: "None", pages: [], timemap: "[]")
        let options = Engraver.a4(evenBars: false)
        // The core's thread held, so the layout is still being made when the notes change.
        let gate = DispatchSemaphore(value: 0)
        let held = Task { await MusicCore.run { gate.wait() } }
        let making = Task { await model.engraving(options, of: gone) }
        for _ in 0..<5 { await Task.yield() }
        model.forgetLayouts()
        gate.signal()
        await held.value
        guard case .failure = await making.value else { return XCTFail("no piece 9999") }
        XCTAssertFalse(model.hasFailed(options), "made for the notes before the change: not kept")
    }

    /// A piece opened at a step is laid out for the screen at once, not on A4 first (`OpenPiece.open` with the room
    /// known), and its layout is the one kept for the screen, not made again; at step 0, the A4 pages.
    func testAPieceOpenedAtAStepIsEngravedOnceForTheScreen() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let first = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title, room: Self.room).get()
        defer { _ = MusicCore.close(piece: first.id) }
        XCTAssertNil(first.layout, "step 0: the A4 pages")
        let set = await PieceCore(piece: first.id).setLargerNotes(7).value
        XCTAssertEqual(set?.step, 7)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).motiff.json")
        defer { try? FileManager.default.removeItem(at: file) }
        try await ProjectFiles.save(piece: first.id, to: file)

        let opened = try await OpenPiece.open(fileName: file.lastPathComponent, data: Data(contentsOf: file), language: "en", room: Self.room).get()
        defer { _ = MusicCore.close(piece: opened.id) }
        let options = Engraver.larger(percent: 170, page: Self.room, evenBars: DeviceSettings.shared.isOn("score.evenBars"))
        XCTAssertEqual(opened.layout, options, "laid out for the screen as it opened")
        let page = try XCTUnwrap(ReferenceEngraving.viewBox(try XCTUnwrap(opened.pages.first)))
        XCTAssertEqual(page.width / page.height, Double(Self.room.width / Self.room.height), accuracy: 0.002, "a page of the room's shape")
        let model = LargerNotesModel()
        await model.read(opened)
        let kept = try await model.engraving(options, of: opened).get()
        XCTAssertEqual(kept.pages, opened.pages, "the pages it opened with, not made again")
    }

    /// A real piece at 170 % for the landscape room: the same bars on more, shorter pages of the room's shape, the layout
    /// made once and kept, and made again the same once the notes change (the lead's decision 2, rule 3).
    func testTheLayoutForTheScreenHoldsTheSameBarsAndIsMadeOnce() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let model = LargerNotesModel()
        let options = Engraver.larger(percent: 170, page: Self.room, evenBars: false)
        let larger = try await model.engraving(options, of: piece).get()

        func count(_ kind: String, in pages: [String]) -> [Int] {
            pages.map { $0.components(separatedBy: "class=\"\(kind)\"").count - 1 }
        }
        XCTAssertEqual(count("measure", in: larger.pages).reduce(0, +), count("measure", in: piece.pages).reduce(0, +), "every bar, once")
        XCTAssertLessThan(count("system", in: larger.pages)[0], count("system", in: piece.pages)[0], "fewer systems to a page")
        XCTAssertGreaterThan(larger.pages.count * 2, piece.pages.count, "two A4 pages a view, one page of the room's shape")
        let page = try XCTUnwrap(ReferenceEngraving.viewBox(larger.pages[0]))
        XCTAssertEqual(page.width / page.height, Double(Self.room.width / Self.room.height), accuracy: 0.002, "a page of the room's shape")

        let kept = try await model.engraving(options, of: piece).get()
        XCTAssertEqual(kept.pages, larger.pages, "made once, kept")
        model.forgetLayouts()
        let again = try await model.engraving(options, of: piece).get()
        XCTAssertEqual(count("system", in: again.pages), count("system", in: larger.pages), "the same options lay the same systems out")
        XCTAssertEqual(count("measure", in: again.pages), count("measure", in: larger.pages))
    }
}
