import CoreGraphics
import XCTest

@testable import MotiffLab

/// «Ноты крупнее» on the Notes view (spec score-reading §4.3, ADR 0036 section 3, v1.7 e-6): the step the project keeps,
/// the page of the screen's shape the notes are laid out on, and the layout, the same for the same options and kept.
/// Where a pencil mark lands on the layout for the screen: tests/shared/score-geometry.test.mjs.
@MainActor
final class LargerNotesTests: XCTestCase {
    /// An 11-inch iPad in landscape, with the strips and the safe area taking 156 points of its height.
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

    /// The page is the screen's, not the window's (E-score-15): the screen either way round gives the same page for an
    /// orientation, so Split View and Stage Manager never lay the notes out again; no room, no page.
    func testThePageIsTheScreensRoomForTheOrientation() {
        let turned = CGSize(width: Self.screen.height, height: Self.screen.width)
        XCTAssertEqual(ScreenPage.size(screen: Self.screen, landscape: true, chrome: 156, margin: 16), Self.room)
        XCTAssertEqual(ScreenPage.size(screen: turned, landscape: true, chrome: 156, margin: 16), Self.room)
        XCTAssertEqual(ScreenPage.size(screen: Self.screen, landscape: false, chrome: 156, margin: 16), CGSize(width: 802, height: 1006))
        XCTAssertEqual(ScreenPage.size(screen: CGSize(width: 834.4, height: 1194), landscape: false, chrome: 156, margin: 16)?.width, 802, "whole points")
        XCTAssertNil(ScreenPage.size(screen: Self.screen, landscape: true, chrome: 900, margin: 16))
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

        model.showing(model.options(page: Self.room, evenBars: false))
        let numbered = model.layout
        XCTAssertNotEqual(numbered, 0)
        model.showing(model.options(page: Self.room, evenBars: false))
        XCTAssertEqual(model.layout, numbered, "the same layout shown again is the same")
        model.showing(Engraver.larger(percent: 200, page: CGSize(width: 802, height: 1006), evenBars: false))
        XCTAssertNotEqual(model.layout, numbered, "a turn of the iPad is a layout of its own")
        model.showing(nil)
        XCTAssertEqual(model.layout, 0)

        let lower = CGSize(width: 1162, height: 600)
        XCTAssertEqual(model.room(landscape: true) { lower }, lower, "no layout shown yet: the room as measured")
        model.landscape = true
        model.showing(model.options(page: Self.room, evenBars: false), room: Self.room)
        XCTAssertEqual(model.room(landscape: true) { lower }, Self.room, "kept: the shelf lifted over a keyboard's bar lays nothing out again")
        XCTAssertNil(model.room(landscape: false) { nil }, "the other orientation is measured on its own")

        // Notes shown over the piece (other versions, drafts) open on a screen of their own, with a controller and a
        // model of their own (`ScoreScreenSources.shownViewScreen`): no step, so no row (`largerNotesChoice` is nil), the
        // A4 pages and no «крупно»; the piece's own model under them keeps its layout for when they go (lead decision 27).
        model.showing(model.options(page: Self.room, evenBars: false), room: Self.room)
        let underneath = model.layout
        var shown = piece
        shown.shownOnly = true
        let over = LargerNotesModel()
        over.landscape = true
        await over.read(shown)
        XCTAssertNil(over.answer, "notes shown over the piece have no step of their own")
        XCTAssertNil(over.options(page: Self.room, evenBars: false), "the A4 pages")
        over.showing(nil)
        XCTAssertEqual(over.layout, 0, "the strip says nothing «крупно»")
        XCTAssertEqual(model.layout, underneath, "the piece's layout is still there when the view over it goes")
        XCTAssertEqual(model.options(page: Self.room, evenBars: false), model.shown)

        model.open()
        await model.read(shown)
        XCTAssertNil(model.answer, "read for notes shown only: none")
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
