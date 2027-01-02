import UIKit
import XCTest

@testable import MotiffLab

/// The stylus on the notes (kit «Полка», ST-01; ScoreStylus, StylusHand): where it writes, a dot and a press of a sign, and
/// the hand beside it. Who takes a touch is StylusTests', what the page does tests/shared/page-stylus and page-palm.
@MainActor
final class ScoreStylusTests: XCTestCase {
    /// A page whose every press of the stylus lands on a sign, or none does.
    @MainActor
    private final class Page: ScorePage {
        var signs = false
        /// No bar is found for a stroke.
        var noBars = false
        /// Every dot lands on the empty paper.
        var paper = false
        private(set) var commands: [PageCommand] = []
        /// How far round the eraser's points its press reaches, in the page's pixels.
        private(set) var reach: Double?
        /// The stroke kept last.
        private var anchored: [String: Any]?

        func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
            commands.append(command)
            switch command {
            case .pressSign: return signs
            case .onPaper: return paper
            case .rub:
                reach = (argument as? [String: Any])?["reach"] as? Double
                return nil
            case .anchor where noBars: return [String: Any]()
            case .anchor:
                anchored = ["id": "s\(commands.count)", "tool": "pen", "colour": "graphite", "size": 0.16, "bar": 0, "u": 0.1, "v": 1.0,
                            "points": [2.0, 0.0, 0.5], "pressure": 0.5]
                return anchored
            default: return nil
            }
        }

        func post(_ command: PageCommand, _ argument: Any) {
            commands.append(command)
        }
    }

    private let page = Page()

    /// The notes of the example piece, drawn.
    private func notes() async throws -> ScoreController {
        let example = try XCTUnwrap(OpenPiece.example, "the example piece is in the app")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        addTeardownBlock { _ = MusicCore.close(piece: piece.id) }
        let score = ScoreController(mode: .select)
        score.scorePage = page
        score.show(piece)
        score.shown = true
        return score
    }

    /// Waits for `holds` and says what did not come.
    private func comes(_ holds: @escaping () -> Bool, _ why: String = "", line: UInt = #line) async {
        await until(5, holds)
        XCTAssertTrue(holds(), why, line: line)
    }

    /// INK-01 (Andrei, 31 December): the stylus is a pointer until the pencil is on, and one again after its ×.
    func testTheStylusPointsUntilThePencilIsOnAndAgainAfterIt() async throws {
        let saved = PenMemory.saved()
        defer { PenMemory.keep(saved) }
        let score = try await notes(), pen = score.penModel, pan = score.webView.scrollView.panGestureRecognizer
        let pencil = NSNumber(value: UITouch.TouchType.pencil.rawValue)
        let touch = try XCTUnwrap(score.webView.gestureRecognizers?.compactMap { $0 as? SheetTouch }.first)
        await comes { pen.penOn }
        func points(_ why: String, line: UInt = #line) {
            XCTAssertFalse(score.ink.gesture.isEnabled, why, line: line)
            XCTAssertTrue(pan.allowedTouchTypes.contains(pencil), why, line: line)
            XCTAssertTrue(touch.takes(.pencil), "one that slips a little is a touch as a finger's: \(why)", line: line)
            XCTAssertNil(score.ink.hover.look(CGPoint(x: 10, y: 10)), why, line: line)
        }
        points("the notes show")
        pen.draw(with: .pencil)
        XCTAssertTrue(score.ink.gesture.isEnabled && score.ink.gesture.allowedTouchTypes.contains(pencil))
        XCTAssertFalse(pan.allowedTouchTypes.contains(pencil) || touch.takes(.pencil), "nor does it move the sheet or touch it")
        XCTAssertNotNil(score.ink.hover.look(CGPoint(x: 10, y: 10)))
        pen.stopDrawing()
        points("×")

        StylusAtOnce.shared.on = true
        defer { StylusAtOnce.shared.on = false }
        await comes({ score.ink.gesture.isEnabled }, "«Стилус сразу пишет»")
        XCTAssertEqual(score.ink.gesture.allowedTouchTypes, [pencil], "never a finger")
        StylusAtOnce.shared.on = false
        await comes { !score.ink.gesture.isEnabled }
        points("the switch off")
    }

    func testTheStylusWritesWithThePencilOnAndNotWhereNothingIsDrawn() async throws {
        let saved = PenMemory.saved()
        defer { PenMemory.keep(saved) }
        let score = try await notes()
        let writes = {
            if score.penModel.penOn, !score.penModel.fingerOn { score.penModel.draw(with: .pencil) }
            return score.penModel.penOn && score.ink.gesture.isEnabled
        }
        await comes(writes, "the notes show")
        let pencil = NSNumber(value: UITouch.TouchType.pencil.rawValue)

        let elsewhere: [(String, (Bool) -> Void)] = [
            ("a phrase's boundary waits for its place", { score.phraseSigns.tool = $0 }),
            ("a digit waits for its note", { score.fingering.take(tool: $0) }),
            ("sight-reading", { score.showConcert($0) }),
            ("the PDF covers the notes", { score.cover = $0 ? .pdf : nil }),
        ]
        score.fingering.show(panel: true)
        await comes(writes, "«Пальцы» open leaves the pen: only its touch of a note is the panel's")
        for (place, turn) in elsewhere {
            turn(true)
            await comes({ !score.penModel.penOn && !score.ink.gesture.isEnabled }, place)
            XCTAssertNil(score.penModel.drawing, "the pencil is put away: \(place)")
            XCTAssertTrue(score.webView.scrollView.panGestureRecognizer.allowedTouchTypes.contains(pencil), "there it does what a finger does: \(place)")
            turn(false)
            await comes(writes, "again after: \(place)")
        }
    }

    /// 1.x left its eraser or its colour in hand with nothing on the screen to say so; an eraser taken since has its sign.
    func testTheStylusTapsLikeAFingerWhileALabelsNewPlaceIsAsked() async throws {
        let score = try await notes()
        await comes { score.penModel.penOn }
        score.labelSigns.ask(0..<1_920)
        await comes({ !score.penModel.penOn }, "its tap is the new place")
        score.labelSigns.ask(nil)
        await comes { score.penModel.penOn }
    }

    /// #1434: «назад» on the margin puts a label led to other bars back, and «вперёд» leads it again.
    func testALabelLedIsTakenBackAndLedAgain() async throws {
        let score = try await notes(), model = score.penModel
        // The steps begin once the notes open for writing; one kept before that goes with the journal's opening.
        await comes { score.penModel.penOn }
        let was = try XCTUnwrap(PlaceLabelEntry(["onset": 240, "end": 1680, "name": "трель", "at": "2026-12-30T09:00:00Z"]))
        let now = try XCTUnwrap(PlaceLabelEntry(["onset": 3120, "end": 4560, "name": "трель", "at": "2026-12-30T09:00:00Z"]))
        var exchanged: [LabelStep] = []
        model.exchangeLabels = { exchanged.append($0) }
        model.keep(LabelStep(taken: [was], put: [now]))
        await model.keepLast()
        XCTAssertTrue(model.canUndo)
        model.undo()
        await model.keepLast()
        XCTAssertEqual(exchanged, [LabelStep(taken: [now], put: [was])])
        model.redo()
        await model.keepLast()
        XCTAssertEqual(exchanged.last, LabelStep(taken: [was], put: [now]))
        // Read of the score itself: the pen holds it weakly, so it has to live until here.
        XCTAssertTrue(score.penModel.canUndo)
    }

    func testAnEraserLeftFromAnOlderVersionDoesNotComeInHandAndOneTakenSinceStays() {
        let saved = PenMemory.saved(), used = UserDefaults.standard.bool(forKey: StylusHand.usedKey)
        defer {
            PenMemory.keep(saved)
            UserDefaults.standard.set(used, forKey: StylusHand.usedKey)
        }
        for (left, since, now) in [(ActiveTool.eraser, false, ActiveTool.marker), (.eraser, true, .eraser)] {
            UserDefaults.standard.set(since, forKey: StylusHand.usedKey)
            PenMemory.keep(PenState(active: left, previous: .marker))
            let score = ScoreController(mode: .select)
            XCTAssertEqual(score.penModel.pen.active, now, "\(left), used since: \(since)")
        }
    }

    func testThePencilsGestureAndTheIPadsOwnTakeBackWhereItWritesAlone() async throws {
        let saved = PenMemory.saved(), used = UserDefaults.standard.bool(forKey: StylusHand.usedKey)
        defer {
            PenMemory.keep(saved)
            UserDefaults.standard.set(used, forKey: StylusHand.usedKey)
        }
        let score = try await notes()
        await comes { score.penModel.penOn }
        score.penModel.pen.choose(.pencil)
        let undo = try XCTUnwrap(score.webView.undoManager)
        XCTAssertFalse(undo.canUndo)
        score.stylus.wrote([InkSample(CGPoint(x: 10, y: 10)), InkSample(CGPoint(x: 60, y: 10))])
        await comes({ undo.canUndo }, "three fingers have a step to take back")
        undo.undo()
        await comes { undo.canRedo }
        score.ink.pencil.perform(.eraser, PencilPose())
        XCTAssertEqual(score.penModel.tool, .pen(score.penModel.pen.pencil.ink), "with the pencil away the stylus holds no tool to change")
        score.penModel.draw(with: .pencil)
        score.ink.pencil.perform(.eraser, PencilPose())
        XCTAssertEqual(score.penModel.tool, .eraser)
        score.ink.pencil.perform(.palette, PencilPose(tip: CGPoint(x: 90, y: 80), barrel: 45))
        XCTAssertEqual(score.stylus.palette.open, StylusPalette.Tip(at: CGPoint(x: 90, y: 80), barrel: 45))
        XCTAssertEqual(score.penModel.tool, .eraser)
        score.ink.hold(true, pencil: true)
        score.ink.pencil.perform(.eraser, PencilPose())
        XCTAssertEqual(score.penModel.tool, .eraser, "a stroke being written keeps its tool")
        score.ink.hold(false, pencil: true)
        score.stylus.notesAway = true
        XCTAssertFalse(undo.canRedo, "two places side by side or the whole piece in place of the notes")
        score.stylus.notesAway = false
        XCTAssertTrue(undo.canRedo)
        score.cover = .pdf
        await comes { !score.penModel.penOn }
        score.ink.pencil.perform(.eraser, PencilPose())
        XCTAssertEqual(score.penModel.tool, .eraser, "not where nothing is drawn")
        XCTAssertFalse(undo.canRedo)
    }

    /// #1135: a drawing tool of the capsule gives the pen to one finger too, and × takes it back.
    func testAFingerWritesWhileTheCapsulesToolIsOn() async throws {
        let saved = PenMemory.saved()
        defer { PenMemory.keep(saved) }
        let used = UserDefaults.standard.bool(forKey: StylusHand.usedKey)
        defer { UserDefaults.standard.set(used, forKey: StylusHand.usedKey) }
        UserDefaults.standard.set(false, forKey: StylusHand.usedKey)
        let score = try await notes(), pen = score.penModel, pan = score.webView.scrollView.panGestureRecognizer
        await comes { pen.penOn }
        let finger = NSNumber(value: UITouch.TouchType.direct.rawValue)
        pen.draw(with: .fill)
        XCTAssertEqual(pen.drawing, .fill)
        XCTAssertEqual(score.ink.gesture.allowedTouchTypes.contains(finger), !InkInput.stylusPreferred)
        XCTAssertEqual(pan.minimumNumberOfTouches, InkInput.stylusPreferred ? 1 : 2)
        pen.fill(0, 1_920)
        XCTAssertNotNil(pen.pen.filling, "on until another tool")
        score.stylus.uses()
        XCTAssertFalse(score.ink.gesture.allowedTouchTypes.contains(finger), "a stylus came")
        pen.stopDrawing()
        XCTAssertNil(pen.drawing)
        XCTAssertNil(pen.pen.filling)
        XCTAssertFalse(score.ink.gesture.allowedTouchTypes.contains(finger))
        XCTAssertEqual(pan.minimumNumberOfTouches, 1)
        pen.draw(with: .eraser)
        score.cover = .pdf
        await comes({ pen.drawing == nil }, "the notes covered: the capsule's tool waits for nothing")
    }

    func testAnEraserOverHiddenDrawingsOnlyShowsThem() async throws {
        let score = try await notes()
        score.marksModel.showLayers(["ink"], false)
        score.stylus.rubbed([CGPoint(x: 10, y: 10)], reach: 6, lifted: false)
        XCTAssertFalse(score.marksModel.hiddenLayers.contains("ink"))
        score.stylus.rubbed([CGPoint(x: 60, y: 10)], reach: 6, lifted: true)
        score.stylus.rubbed([CGPoint(x: 60, y: 10)], reach: 6, lifted: true)
        await comes { self.page.commands.contains(.rubEnd) }
        XCTAssertEqual(page.commands.filter { $0 == .rubEnd }.count, 1, "the press after it rubs")
        XCTAssertEqual(try XCTUnwrap(page.reach), 6, accuracy: 0.01, "as much as its ring shows (ST-16)")
    }

    /// 4.11.9, «Слои»: the eraser's dot that takes the panels away takes nothing else.
    func testAnErasersDotThatTakesThePanelsAwayRubsNothingOut() async throws {
        let score = try await notes(), panels = PolkaPanelsAway(), at = CGPoint(x: 50, y: 50)
        score.stylus.panel.follow(panels) { true } turn: { _ in } again: { {} }
        page.paper = true
        score.stylus.rubbed([at], reach: 6, lifted: true, press: [InkSample(at)])
        await comes { self.page.commands.contains(.rubEnd) }
        XCTAssertTrue(panels.away)
        XCTAssertFalse(page.commands.contains(.rub))
        score.stylus.rubbed([at], reach: 6, lifted: true, press: [InkSample(at)])
        await comes({ self.page.commands.contains(.rub) }, "nothing to take away: it rubs")
    }

    func testAPressOfASignLeavesNothingAndADotOnPaperOrALineOverASignStays() async throws {
        let score = try await notes()
        let dot = [InkSample(CGPoint(x: 50, y: 50)), InkSample(CGPoint(x: 52, y: 51))]
        page.signs = true
        score.stylus.wrote(dot)
        await comes { self.page.commands.contains(.pressSign) }
        score.stylus.wrote(dot + [InkSample(CGPoint(x: 90, y: 50))])
        await comes({ self.page.commands.contains(.anchor) }, "a line through a sign is a stroke")
        XCTAssertEqual(page.commands.filter { $0 == .pressSign || $0 == .anchor }, [.pressSign, .anchor], "the dot kept nothing, and the line asked for no sign")
        page.signs = false
        score.stylus.wrote(dot)
        await comes({ self.page.commands.filter { $0 == .anchor }.count == 2 }, "on clean paper the dot stays")
    }

    func testTheFirstStrokeShowsTheDrawingsHiddenInTheNotes() async throws {
        let score = try await notes()
        score.marksModel.showLayers(["ink"], false)
        XCTAssertTrue(score.marksModel.hiddenLayers.contains("ink"))
        score.stylus.wrote([InkSample(CGPoint(x: 10, y: 10)), InkSample(CGPoint(x: 60, y: 10))])
        await comes { !score.marksModel.hiddenLayers.contains("ink") }
    }

    /// #1381: a line that goes says so, and «О приложении» says how far the last one came.
    func testAStrokeThatCouldNotBeKeptIsTold() async throws {
        let before = UserDefaults.standard.data(forKey: LastStroke.key)
        defer { UserDefaults.standard.set(before, forKey: LastStroke.key) }
        let score = try await notes()
        var lost = 0
        score.stylus.tells.lost = { lost += 1 }
        page.noBars = true
        score.stylus.wrote([InkSample(CGPoint(x: 10, y: 10)), InkSample(CGPoint(x: 60, y: 10))])
        await comes({ lost == 1 }, "not kept")
        page.signs = true
        score.stylus.wrote([InkSample(CGPoint(x: 10, y: 10))])
        await score.penModel.keepLast()
        XCTAssertEqual(lost, 1, "a sign pressed loses nothing")

        let first = LastStroke(at: Date(timeIntervalSince1970: 1_800_000_000)), second = LastStroke(at: first.at + 1)
        UserDefaults.standard.removeObject(forKey: LastStroke.key)
        let text = UIText(language: "ru")
        XCTAssertEqual(PolkaAboutPage.line(LastStroke.saved, text), "Стилус на этом iPad ещё не писал.")
        first.came(to: .began)
        XCTAssertEqual(LastStroke.saved, first)
        second.came(to: .hidden)
        first.came(to: .shown)
        XCTAssertEqual(LastStroke.saved?.step, .hidden, "the later stroke's word stays")
        XCTAssertTrue(PolkaAboutPage.line(LastStroke.saved, text).hasSuffix(": сохранён, но на странице не виден"), PolkaAboutPage.line(LastStroke.saved, text))
        for step in LastStroke.Step.allCases {
            let key = "polkaSettings.about.stroke.\(step.rawValue)"
            XCTAssertNotEqual(text[key], key, "each step has its words")
        }
    }

    // MARK: - The hand

    func testThePlaceThePalmChoseGoesBackAndOneAButtonChoseStays() async throws {
        let score = try await notes()
        let model = score.selectionModel
        await score.select(0, 1_920)
        let first = try XCTUnwrap(model.selection).onset
        score.ink.hold(true, pencil: true)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(model.selection?.onset, first, "chosen just before the stylus, not on the sheet")

        score.handle(.chosen(["gesture": "palm"], start: 3_840, end: 5_760))
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(model.selection?.onset, first, "beside the stylus the palm chooses nothing")
        score.ink.hold(false, pencil: true)

        try await Task.sleep(for: .milliseconds(700))
        score.handle(.chosen(["gesture": "g1"], start: 3_840, end: 5_760))
        await comes({ model.selection?.onset != first }, "a finger chooses")
        score.ink.hold(true, pencil: true)
        await comes({ model.selection?.onset == first }, "it was the palm's")
        XCTAssertEqual(model.steps.done.count, 1, "and left no step")
        score.ink.hold(false, pencil: true)

        try await Task.sleep(for: .milliseconds(700))
        score.handle(.chosen(["gesture": "g2"], start: 3_840, end: 5_760))
        score.ink.hold(true, pencil: true)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(model.selection?.onset, first, "still on its way through music-core as the stylus came")
        XCTAssertEqual(model.steps.done.count, 1)
    }

    func testTheLastStrokeIsKeptBeforeThePiecesFileIsSettled() async throws {
        let score = try await notes()
        score.stylus.wrote([InkSample(CGPoint(x: 10, y: 10)), InkSample(CGPoint(x: 60, y: 10))])
        XCTAssertFalse(page.commands.contains(.anchor))
        await score.penModel.keepLast()
        XCTAssertTrue(page.commands.contains(.anchor))
    }

    func testThePalmNeitherHidesThePanelsNorMovesTheSound() {
        let session = PolkaPieceSession(piece: OpenPiece(id: 9_000_791, title: "None", pages: [], timemap: ""))
        session.score.scorePage = page
        session.wire()
        let ink = session.score.ink
        session.score.handle(.blank)
        XCTAssertTrue(session.tools.panels.away)
        ink.hold(true, pencil: true)
        XCTAssertFalse(session.tools.panels.away, "the palm hid them, and the stylus came")
        session.score.stylus.palette.squeezed(at: StylusPalette.Tip())
        session.score.handle(.blank)
        session.score.handle(.place(start: 960, end: 1440))
        session.score.handle(.drag(.grab(.black)))
        XCTAssertNotNil(session.score.stylus.palette.open, "nor closes it the palette (E-stylus-33)")
        XCTAssertNil(session.player.drag, "nor takes it the cursor")
        XCTAssertFalse(session.tools.panels.away)
        XCTAssertEqual(session.player.tick, 0)
        ink.hold(false, pencil: true)
        session.score.handle(.blank)
        XCTAssertFalse(session.tools.panels.away, "as long after it")
        session.player.handle(.grab(.black))
        session.score.handle(.drag(.release))
        XCTAssertNil(session.player.drag, "a cursor held since long before is let go")
    }

    func testTheSheetTakesAFingerAgainOnlyAfterThePalmsTime() async throws {
        let score = try await notes()
        let pan = score.webView.scrollView.panGestureRecognizer
        score.ink.hold(true, pencil: true)
        XCTAssertFalse(pan.isEnabled)
        score.ink.hold(false, pencil: true)
        XCTAssertFalse(pan.isEnabled, "the palm still lies there")
        score.ink.hold(true, pencil: true)
        try await Task.sleep(for: .milliseconds(700))
        XCTAssertFalse(pan.isEnabled, "the next stroke began meanwhile")
        score.ink.hold(false, pencil: true)
        await comes { pan.isEnabled }
    }
}
