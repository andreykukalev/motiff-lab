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
        private(set) var commands: [PageCommand] = []

        func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
            commands.append(command)
            switch command {
            case .pressSign: return signs
            case .anchor: return ["id": "s\(commands.count)", "tool": "pen"]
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

    private func until(_ holds: () -> Bool, _ why: String = "", line: UInt = #line) async throws {
        for _ in 0..<100 where !holds() { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(holds(), why, line: line)
    }

    func testTheStylusWritesWithNothingChosenFirstAndNotWhereNothingIsDrawn() async throws {
        let score = try await notes()
        let writes = { score.penModel.penOn && score.ink.gesture.isEnabled }
        try await until(writes, "the notes show: no pen to turn on")
        let pencil = NSNumber(value: UITouch.TouchType.pencil.rawValue)
        XCTAssertEqual(score.ink.gesture.allowedTouchTypes, [pencil], "a finger never writes")
        XCTAssertFalse(score.webView.scrollView.panGestureRecognizer.allowedTouchTypes.contains(pencil), "nor does the stylus move the sheet")

        let elsewhere: [(String, (Bool) -> Void)] = [
            ("a phrase's boundary waits for its place", { score.phraseSigns.tool = $0 }),
            ("a digit waits for its note", { score.fingering.take($0 ? .tool : nil) }),
            ("sight-reading", { score.showConcert($0) }),
            ("the PDF covers the notes", { score.cover = $0 ? .pdf : nil }),
        ]
        for (place, turn) in elsewhere {
            turn(true)
            try await until({ !writes() }, place)
            XCTAssertTrue(score.webView.scrollView.panGestureRecognizer.allowedTouchTypes.contains(pencil), "there it does what a finger does: \(place)")
            turn(false)
            try await until(writes, "again after: \(place)")
        }
    }

    /// 1.x left its eraser or its colour in hand with nothing on the screen to say so; an eraser taken since has its sign.
    func testAnEraserLeftFromAnOlderVersionDoesNotComeInHandAndOneTakenSinceStays() {
        let saved = PenMemory.saved(), used = UserDefaults.standard.bool(forKey: ScoreStylus.usedKey)
        defer {
            PenMemory.keep(saved)
            UserDefaults.standard.set(used, forKey: ScoreStylus.usedKey)
        }
        for (left, since, now) in [(ActiveTool.eraser, false, ActiveTool.marker), (.eraser, true, .eraser), (.colour, true, .marker)] {
            UserDefaults.standard.set(since, forKey: ScoreStylus.usedKey)
            PenMemory.keep(PenState(active: left, previous: .marker))
            let score = ScoreController(mode: .select)
            XCTAssertEqual(score.penModel.pen.active, now, "\(left), used since: \(since)")
            score.stylus.leaveEraser()
            XCTAssertEqual(score.penModel.pen.active, .marker, "what wrote before it")
        }
    }

    func testThePencilsGestureAndTheIPadsOwnTakeBackWhereItWritesAlone() async throws {
        let saved = PenMemory.saved(), used = UserDefaults.standard.bool(forKey: ScoreStylus.usedKey)
        defer {
            PenMemory.keep(saved)
            UserDefaults.standard.set(used, forKey: ScoreStylus.usedKey)
        }
        let score = try await notes()
        try await until { score.penModel.penOn }
        score.penModel.pen.choose(.pencil)
        let undo = try XCTUnwrap(score.webView.undoManager)
        XCTAssertFalse(undo.canUndo)
        score.stylus.wrote([InkSample(CGPoint(x: 10, y: 10)), InkSample(CGPoint(x: 60, y: 10))])
        try await until({ undo.canUndo }, "three fingers have a step to take back")
        try await until({ score.stylus.margin.shows }, "«назад» has come")
        undo.undo()
        try await until { undo.canRedo }
        score.ink.pencil.perform(.eraser)
        XCTAssertEqual(score.penModel.tool, .eraser)
        score.ink.pencil.perform(.palette)
        XCTAssertEqual(score.penModel.tool, .eraser, "no palette yet")
        score.cover = .pdf
        try await until { !score.penModel.penOn }
        score.ink.pencil.perform(.eraser)
        XCTAssertEqual(score.penModel.tool, .eraser, "not where nothing is drawn")
        XCTAssertFalse(undo.canRedo)
    }

    func testAnEraserOverHiddenDrawingsOnlyShowsThem() async throws {
        let score = try await notes()
        score.marksModel.showLayers(["ink"], false)
        score.stylus.rubbed([CGPoint(x: 10, y: 10)], lifted: false)
        XCTAssertFalse(score.marksModel.hiddenLayers.contains("ink"))
        score.stylus.rubbed([CGPoint(x: 60, y: 10)], lifted: true)
        score.stylus.rubbed([CGPoint(x: 60, y: 10)], lifted: true)
        try await until { page.commands.contains(.rubEnd) }
        XCTAssertEqual(page.commands.filter { $0 == .rubEnd }.count, 1, "the press after it rubs")
    }

    func testAPressOfASignLeavesNothingAndADotOnPaperOrALineOverASignStays() async throws {
        let score = try await notes()
        let dot = [InkSample(CGPoint(x: 50, y: 50)), InkSample(CGPoint(x: 52, y: 51))]
        page.signs = true
        score.stylus.wrote(dot)
        try await until { page.commands.contains(.pressSign) }
        score.stylus.wrote(dot + [InkSample(CGPoint(x: 90, y: 50))])
        try await until({ page.commands.contains(.anchor) }, "a line through a sign is a stroke")
        XCTAssertEqual(page.commands.filter { $0 == .pressSign || $0 == .anchor }, [.pressSign, .anchor], "the dot kept nothing, and the line asked for no sign")
        page.signs = false
        score.stylus.wrote(dot)
        try await until({ page.commands.filter { $0 == .anchor }.count == 2 }, "on clean paper the dot stays")
    }

    func testTheFirstStrokeShowsTheDrawingsHiddenInTheNotes() async throws {
        let score = try await notes()
        score.marksModel.showLayers(["ink"], false)
        XCTAssertTrue(score.marksModel.hiddenLayers.contains("ink"))
        score.stylus.wrote([InkSample(CGPoint(x: 10, y: 10)), InkSample(CGPoint(x: 60, y: 10))])
        try await until { !score.marksModel.hiddenLayers.contains("ink") }
    }

    // MARK: - The hand

    func testWhatTheHandDidJustBeforeTheStylusIsPutBackAndNothingOlder() {
        var now = 100.0
        var back: [String] = []
        let hand = StylusHand { now }
        hand.did { back.append("old") }
        now += 0.6
        hand.stylus(down: true)
        XCTAssertEqual(back, [], "more than half a second before: a finger's own act")
        XCTAssertTrue(hand.rests)
        hand.did { back.append("late") }
        XCTAssertEqual(back, ["late"], "touched before the stylus, told after it")
        hand.stylus(down: false)
        now += 0.4
        XCTAssertTrue(hand.rests, "half a second after it")
        hand.did { back.append("sign") }
        hand.stylus(down: true)
        XCTAssertEqual(back, ["late"], "a phrase the stylus itself pressed stays chosen")
        hand.stylus(down: false)
        now += 1
        XCTAssertFalse(hand.rests)
        hand.did { back.append("palm") }
        now += 0.3
        hand.stylus(down: true)
        hand.stylus(down: false)
        hand.stylus(down: true)
        XCTAssertEqual(back, ["late", "palm"], "once")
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
        session.score.handle(.blank)
        session.score.handle(.place(start: 960, end: 1440))
        XCTAssertFalse(session.tools.panels.away)
        XCTAssertEqual(session.player.tick, 0)
        ink.hold(false, pencil: true)
        session.score.handle(.blank)
        XCTAssertFalse(session.tools.panels.away, "as long after it")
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
        try await until { pan.isEnabled }
    }
}
