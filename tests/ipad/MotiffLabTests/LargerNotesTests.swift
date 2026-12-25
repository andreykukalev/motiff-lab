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
    /// Two A4 pages side by side in that room at 100 %, whole in its height.
    private static let whole = PageViewSettings.LargerPage(sheet: room.height * 210 / 297, page: room)

    private func options(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    /// #1332: in every view and both orientations each step shows the notes as much larger than at 100 % as it says, or
    /// smaller below it, so each is larger than the step before it. Upright they stood smaller at 110 % than at 100 %: the per cent was counted
    /// from an A4 page whole in the room, while the A4 page there stands across its width.
    func testEveryStepShowsTheNotesLargerThanTheStepBeforeInEveryView() throws {
        let screens: [(size: CGSize, safeArea: CGFloat)] = [
            (CGSize(width: 744, height: 1133), 44), (CGSize(width: 768, height: 1024), 20), (CGSize(width: 810, height: 1080), 20),
            (CGSize(width: 834, height: 1194), 44), (CGSize(width: 1032, height: 1376), 44),
        ]
        for (screen, safeArea) in screens {
            for landscape in [false, true] {
                let wide = landscape ? screen.height : screen.width
                let strips = PolkaPieceScreen.pageRoom.strips(wide)
                let laid = try XCTUnwrap(ScreenPage.size(screen: screen, landscape: landscape, safeArea: safeArea, strips: strips, margin: 16))
                // What the screen leaves the notes: under the top row and the strip, over the shelf, in the page's margins.
                let shelf: CGFloat = wide < 1100 ? 152 : 88
                let room = CGSize(width: wide - 32, height: (landscape ? screen.width : screen.height) - safeArea - 52 - 32 - shelf - 32)
                for view in views(landscape: landscape) {
                    let larger = view.largerPage(in: laid)
                    for percent in stride(from: 60, through: 200, by: 10) where percent != 100 {
                        let grown = try unit(Engraver.larger(percent: percent, on: larger, evenBars: false), view, in: room) / Double(shown(a4: view, in: room) / 2100)
                        XCTAssertEqual(grown, Double(percent) / 100, accuracy: 0.005, "\(room), \(view), \(percent) %")
                    }
                }
            }
        }
    }

    /// «Вид страницы» at every turning and size a shape of the screen offers.
    private func views(landscape: Bool) -> [PageViewSettings] {
        PageViewSettings.Turning.allCases.flatMap { turning in
            PageViewSettings.sizes(landscape: landscape).map { size in
                var view = PageViewSettings()
                view.turning = turning
                if landscape { view.landscapeSize = size } else { view.portraitSize = size }
                return view
            }
        }
    }

    /// Whether a page stands across `room` in the view, not whole in it: as score.css shows both the A4 pages and the pages
    /// laid out for the screen (page-shape.test.mjs).
    private func across(_ view: PageViewSettings, _ room: CGSize) -> Bool {
        let landscape = room.width > room.height
        return view.turning == .scroll ? !landscape : view.size(landscape: landscape) == .width
    }

    /// How wide the A4 page stands in `room` at 100 %.
    private func shown(a4 view: PageViewSettings, in room: CGSize) -> CGFloat {
        across(view, room) ? room.width : room.height * 210 / 297
    }

    /// How many points a unit of Verovio's takes on a page laid out for the screen, in `room` in the view.
    private func unit(_ json: String, _ view: PageViewSettings, in room: CGSize) throws -> Double {
        let laid = try options(json)
        let width = try XCTUnwrap(laid["pageWidth"] as? NSNumber).doubleValue
        let height = try XCTUnwrap(laid["pageHeight"] as? NSNumber).doubleValue
        let wide = Double(room.width) / width
        return across(view, room) ? wide : min(wide, Double(room.height) / height)
    }

    /// The larger notes' page: the room's shape, and in landscape across the width A4's, higher than the room, where a page
    /// as low as the room would cut a system at 200 %.
    func testThePageOfTheLargerNotesIsTheRoomsButInLandscapeAcrossTheWidth() {
        let upright = CGSize(width: 802, height: 882)
        var view = PageViewSettings()
        XCTAssertEqual(view.largerPage(in: upright), .init(sheet: 802, page: upright), "upright: across the width")
        XCTAssertEqual(view.largerPage(in: Self.room), Self.whole, "landscape: two side by side, whole in the height")
        view.portraitSize = .page
        view.landscapeSize = .width
        XCTAssertEqual(view.largerPage(in: upright), .init(sheet: 882 * 210 / 297, page: upright))
        XCTAssertEqual(view.largerPage(in: Self.room), .init(sheet: 1162, page: CGSize(width: 1162, height: 1162.0 * 297 / 210)))
        view.turning = .scroll
        XCTAssertEqual(view.largerPage(in: upright), .init(sheet: 802, page: upright), "«Лентой» has no sizes: across the width upright")
        XCTAssertEqual(view.largerPage(in: Self.room), Self.whole, "and two in a row in landscape")
    }

    /// The same step in another «Вид страницы» is another layout where its A4 page stands at another size.
    func testAnotherViewOfThePagesIsAnotherLayoutOfTheSameStep() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let model = LargerNotesModel(), views = PageViewModel.shared, kept = views.settings.landscapeSize
        defer { views.choose(kept, landscape: true) }
        await model.read(piece)
        _ = await model.step(by: 1, on: piece.id)
        views.choose(.two, landscape: true)
        XCTAssertEqual(model.options(page: Self.room, evenBars: false), Engraver.larger(percent: 110, on: Self.whole, evenBars: false))
        views.choose(.width, landscape: true)
        XCTAssertEqual(model.options(page: Self.room, evenBars: false), Engraver.larger(percent: 110, on: views.settings.largerPage(in: Self.room), evenBars: false))
        XCTAssertNotEqual(model.options(page: Self.room, evenBars: false), Engraver.larger(percent: 110, on: Self.whole, evenBars: false))
    }

    /// The A4 page's options but its size: as high as A4's ÷ the percent, as wide as the room's shape makes it.
    func testTheLayoutForTheScreenIsTheA4OptionsOnAPageOfTheRoomsShape() throws {
        let larger = try options(Engraver.larger(percent: 170, on: Self.whole, evenBars: false))
        let a4 = try options(Engraver.a4(evenBars: false))
        XCTAssertEqual((larger["pageHeight"] as? NSNumber)?.intValue, 1747, "2970 ÷ 1.7")
        XCTAssertEqual((larger["pageWidth"] as? NSNumber)?.intValue, 3142, "1747 × 1162 ÷ 646")
        XCTAssertEqual(Set(larger.keys), Set(a4.keys))
        for key in a4.keys where key != "pageWidth" && key != "pageHeight" {
            XCTAssertEqual(larger[key] as? NSObject, a4[key] as? NSObject, key)
        }
        XCTAssertEqual((try options(Engraver.larger(percent: 200, on: Self.whole, evenBars: false))["pageHeight"] as? NSNumber)?.intValue, 1485)
        let even = try options(Engraver.larger(percent: 170, on: Self.whole, evenBars: true))
        XCTAssertEqual((even["spacingNonLinear"] as? NSNumber)?.doubleValue, 0.9, "even bars stay even")
        XCTAssertEqual(Engraver.larger(percent: 170, on: Self.whole, evenBars: false), Engraver.larger(percent: 170, on: Self.whole, evenBars: false),
                       "the same options are the same text, so a layout made is found again (the lead's decision 2)")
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
        XCTAssertEqual(ScreenPage.size(screen: Self.screen, landscape: true, safeArea: 44, strips: 112, margin: 16), Self.room, "and so the full screen's page")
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

    /// Over pages laid out for the screen the page is told one page, whole but at «По ширине» (E-score-19).
    func testOverPagesForTheScreenAPageShowsWhole() {
        let two = PageViewSettings.Shown(turning: .pages, size: .two)
        XCTAssertEqual(two.onScreenPages(true), PageViewSettings.Shown(turning: .pages, size: .page))
        XCTAssertEqual(two.onScreenPages(false), two)
        let wide = PageViewSettings.Shown(turning: .pages, size: .width)
        XCTAssertEqual(wide.onScreenPages(true), wide, "«По ширине» stays across the width, whatever lies under the notes")
        let scrolled = PageViewSettings.Shown(turning: .scroll, size: .width)
        XCTAssertEqual(scrolled.onScreenPages(true), PageViewSettings.Shown(turning: .scroll, size: .page))
    }

    /// The facade's answers as data (tests/contracts/facade-answers/marks.json): the step, its percent, the first step and the last.
    func testTheStepsAnswersDecode() throws {
        let read = try XCTUnwrap(FacadeAnswerFixturesTests.answers("marks", call: "largerNotes").first)
        XCTAssertEqual(FacadeAnswer.decode(LargerNotesAnswer.self, read.text, of: "largerNotes"), LargerNotesAnswer(step: 0, percent: 100, minStep: -4, maxStep: 10),
                       "a piece with no step saved opens at 100 %, on the A4 pages")
        let set = try XCTUnwrap(FacadeAnswerFixturesTests.answers("marks", call: "largerNotes.set").first)
        XCTAssertEqual(set.request?["step"] as? Int, 7)
        XCTAssertEqual(FacadeAnswer.decode(LargerNotesAnswer.self, set.text, of: "largerNotes.set"), LargerNotesAnswer(step: 7, percent: 170, minStep: -4, maxStep: 10))
    }

    /// Two steps pressed before music-core answers the first (E-score-18): the answers come back each in a task of its
    /// own, and when the first step's arrives after the second's, the second's stays, as the project keeps it. (The
    /// iPad run of 22.12 had the first step's answer last and showed step 8 with step 9 kept.)
    func testAnEarlierStepsAnswerArrivingLateDoesNotReplaceTheLaterSteps() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let model = LargerNotesModel()
        await model.read(piece)
        let first = try XCTUnwrap(model.beginAsk(by: 1))
        let second = try XCTUnwrap(model.beginAsk(by: 1))
        XCTAssertEqual([first.step, second.step], [1, 2], "both count")

        XCTAssertTrue(model.took(LargerNotesAnswer(step: 2, percent: 120, minStep: -4, maxStep: 10), for: second))
        XCTAssertTrue(model.took(LargerNotesAnswer(step: 1, percent: 110, minStep: -4, maxStep: 10), for: first))
        XCTAssertEqual(model.answer?.step, 2, "the later step's answer")
        XCTAssertEqual(model.beginAsk(by: 1)?.step, 3, "and the next step counts from it")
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

        let less = await model.step(by: -9, on: piece.id)
        XCTAssertTrue(less)
        XCTAssertEqual(model.answer?.percent, 60, "the smallest")
        XCTAssertEqual(model.options(page: Self.room, evenBars: false), Engraver.larger(percent: 60, on: Self.whole, evenBars: false))
        let least = await model.step(by: -1, on: piece.id)
        XCTAssertFalse(least, "none past the first")
        let set = await model.step(by: 11, on: piece.id)
        XCTAssertTrue(set)
        XCTAssertEqual(model.answer, LargerNotesAnswer(step: 7, percent: 170, minStep: -4, maxStep: 10))
        XCTAssertEqual(model.options(page: Self.room, evenBars: false), Engraver.larger(percent: 170, on: Self.whole, evenBars: false))
        XCTAssertNil(model.options(page: nil, evenBars: false), "no room known yet: the A4 pages")

        // Pressed twice before music-core answers the first: both count (E-score-18).
        async let first = model.step(by: 1, on: piece.id)
        async let second = model.step(by: 1, on: piece.id)
        let pressed = await [first, second]
        XCTAssertEqual(pressed, [true, true])
        XCTAssertEqual(model.answer?.step, 9)
        let past = await model.step(by: 5, on: piece.id)
        XCTAssertTrue(past)
        XCTAssertEqual(model.answer, LargerNotesAnswer(step: 10, percent: 200, minStep: -4, maxStep: 10), "no step past the last")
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
        XCTAssertTrue(model.showing(Engraver.larger(percent: 200, on: .init(sheet: 802, page: CGSize(width: 802, height: 882)), evenBars: false), larger).changed)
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
        let options = Engraver.larger(percent: 170, on: Self.whole, evenBars: false)
        guard case .failure = await model.engraving(options, of: gone) else { return XCTFail("no piece 9999 to lay out") }
        XCTAssertTrue(model.hasFailed(options))
        model.forgetLayouts()
        XCTAssertFalse(model.hasFailed(options))
    }

    /// A layout that failed in another key is kept failed by its semitones, so the written notes' layout is still tried.
    func testAFailureIsKeptByTheSemitonesToo() async {
        let model = LargerNotesModel()
        let gone = OpenPiece(id: 9999, title: "None", pages: [], timemap: "[]")
        let options = Engraver.a4(evenBars: false)
        guard case .failure = await model.engraving(options, of: gone, semitones: 3) else { return XCTFail("no piece 9999") }
        XCTAssertTrue(model.hasFailed(options, semitones: 3))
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
        let options = Engraver.larger(percent: 170, on: Self.whole, evenBars: DeviceSettings.shared.isOn("score.evenBars"))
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
        let options = Engraver.larger(percent: 170, on: Self.whole, evenBars: false)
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
