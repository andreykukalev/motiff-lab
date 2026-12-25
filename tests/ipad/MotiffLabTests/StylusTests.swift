import CoreGraphics
import PDFKit
import UIKit
import XCTest

@testable import MotiffLab

/// Whose a touch is (kit «Полка», ST-01), the stroke written looks as the stroke kept and the eraser cuts along its path
/// (#479 item 7), and what the iPad's setting for the Pencil's double tap and squeeze asks: the pure parts. Where the stylus
/// writes: ScoreStylusTests.
final class StylusTests: XCTestCase {
    // MARK: - Whose a touch is

    private let writes = InputRules(writers: [.stylus])

    func testWhereTheStylusWritesItOnlyWritesAndTheFingerDoesAllTheRest() {
        XCTAssertTrue(writes.inks(.stylus))
        XCTAssertFalse(writes.taps(.stylus), "a tap of it is a dot")
        XCTAssertFalse(writes.scrolls(.stylus), "nor does a stroke from right to left turn the page")
        XCTAssertFalse(writes.choosesPlaces(.stylus))
        XCTAssertFalse(writes.takesHandles(.stylus))
        XCTAssertFalse(writes.writes(.finger))
        XCTAssertTrue(writes.taps(.finger) && writes.scrolls(.finger) && writes.choosesPlaces(.finger) && writes.takesHandles(.finger))
        XCTAssertEqual(writes.scrollFingers, 1)
        let pen = writes.page["pen"] as? [String: Any]
        XCTAssertEqual(pen?["select"] as? String, "none")
        XCTAssertEqual(pen?["tap"] as? Bool, false)
        XCTAssertEqual(pen?["handles"] as? Bool, false)
        XCTAssertEqual((writes.page["touch"] as? [String: Any])?["select"] as? String, "touch")
    }

    func testAStrokeAtAHandleOrTheCursorIsThePensAndAFingerThatWritesLeavesThemAlone() {
        XCTAssertTrue(writes.inkTakes(.stylus, onHandle: true), "so no edge moves")
        XCTAssertFalse(writes.inkTakes(.finger, onHandle: false), "a finger beside it never writes")
        let finger = InputRules(writers: [.finger])
        XCTAssertTrue(finger.inkTakes(.finger, onHandle: false))
        XCTAssertFalse(finger.inkTakes(.finger, onHandle: true))
        XCTAssertEqual(finger.scrollFingers, 2, "one writes, two scroll")
        for pointer in InputRules.Pointer.allCases {
            XCTAssertFalse(InputRules().inkTakes(pointer, onHandle: false), "nothing writes: \(pointer)")
        }
    }

    func testOnAPdfNothingIsChosen() {
        let rules = InputRules(surface: .pdf)
        XCTAssertFalse(rules.choosesPlaces(.stylus) || rules.choosesPlaces(.finger))
        XCTAssertTrue(rules.scrolls(.stylus))
        XCTAssertTrue(InputRules(writers: [.stylus], surface: .pdf).inks(.stylus), "the same rules hold on a PDF's pages")
    }

    /// The cursor is a line taken by itself, so a finger anywhere down it, within the 44 pt target, drags it; a handle of the
    /// place is reached round its centre.
    func testAFingerReachesTheCursorAnywhereDownItAndAHandleRoundItsCentre() {
        XCTAssertEqual(InputRules.handleReach * 2, 44, "a handle's target is 44 points across")
        let line = HeadGrip(top: CGPoint(x: 100, y: 40), bottom: CGPoint(x: 100, y: 240))
        XCTAssertTrue(InputRules.reaches(grips: [line], CGPoint(x: 115, y: 200)), "near the line's foot, far from its middle")
        XCTAssertTrue(InputRules.reaches(grips: [line], CGPoint(x: 78, y: 60)), "22 pt beside it, near the top")
        XCTAssertFalse(InputRules.reaches(grips: [line], CGPoint(x: 123, y: 140)), "beyond the reach beside it")
        XCTAssertTrue(InputRules.reaches(grips: [line], CGPoint(x: 100, y: 262)), "22 pt past its bottom")
        XCTAssertFalse(InputRules.reaches(grips: [line], CGPoint(x: 100, y: 263)), "past the bottom's reach")
        XCTAssertFalse(InputRules.reaches(grips: [line], CGPoint(x: 110, y: 17)), "past the top's reach, diagonally")
        XCTAssertTrue(InputRules.reaches([CGPoint(x: 300, y: 30)], CGPoint(x: 315, y: 45)))
        XCTAssertFalse(InputRules.reaches([CGPoint(x: 300, y: 30)], CGPoint(x: 300, y: 53)))
        XCTAssertFalse(InputRules.reaches(grips: [], CGPoint(x: 100, y: 100)))
    }

    func testWithTheColourBarsThePointerThatWritesColoursThroughThePage() {
        // Finding 31: the colour bars colour on the page; the pen's own gesture takes no stroke.
        let bars = InputRules(writers: [.stylus], colour: "forest")
        XCTAssertTrue(bars.colours(.stylus))
        XCTAssertFalse(bars.inks(.stylus), "no stroke is written")
        XCTAssertFalse(bars.colours(.finger))
        XCTAssertFalse(bars.taps(.stylus), "its tap colours and moves no cursor")
        XCTAssertFalse(bars.inkTakes(.stylus, onHandle: false))
        XCTAssertEqual(bars.page["colour"] as? String, "forest")
        XCTAssertEqual((bars.page["pen"] as? [String: Any])?["colour"] as? Bool, true)
        XCTAssertEqual((bars.page["touch"] as? [String: Any])?["colour"] as? Bool, false)
        XCTAssertFalse(InputRules(colour: "amber").colours(.stylus), "only where it writes")
        XCTAssertFalse(InputRules(writers: [.stylus], surface: .pdf, colour: "amber").colours(.stylus), "a PDF has no bars")
        XCTAssertNil(writes.page["colour"])
    }

    // MARK: - The stroke's outline

    func testThePressureSetsTheThicknessForThePencilOnly() {
        XCTAssertEqual(InkSample.pressure(force: 1, pencil: true), 0.5)
        XCTAssertEqual(InkSample.pressure(force: 3, pencil: true), 1)
        XCTAssertEqual(InkSample.pressure(force: 0, pencil: true), 0.5, "a Pencil that reports no force is an ordinary press")
        XCTAssertEqual(InkSample.pressure(force: 1, pencil: false), 0.5)
        XCTAssertEqual(InkOutline.radius(2, pressure: 0.5, followsPressure: true), 2)
        XCTAssertEqual(InkOutline.radius(2, pressure: 1, followsPressure: true), 3)
        XCTAssertEqual(InkOutline.radius(2, pressure: 0, followsPressure: true), 1)
        XCTAssertEqual(InkOutline.radius(2, pressure: 1, followsPressure: false), 2, "the highlighter keeps its width")
        let eased = InkOutline.radii([InkSample(.zero, pressure: 0), InkSample(.zero, pressure: 1), InkSample(.zero, pressure: 0)], radius: 2, followsPressure: true)
        XCTAssertEqual(eased, [1.5, 2, 1.5], "each point's thickness is eased with its neighbours'")
    }

    func testTheOutlineIsTheStrokesWidthWithRoundEnds() {
        let line = [InkSample(CGPoint(x: 0, y: 0)), InkSample(CGPoint(x: 50, y: 0)), InkSample(CGPoint(x: 100, y: 0))]
        let box = InkOutline.path(line, radius: 2, followsPressure: true).boundingBoxOfPath
        XCTAssertEqual(box.minX, -2, accuracy: 1e-6, "a round end before the first point")
        XCTAssertEqual(box.maxX, 102, accuracy: 1e-6, "and after the last")
        XCTAssertEqual(box.minY, -2, accuracy: 1e-6)
        XCTAssertEqual(box.maxY, 2, accuracy: 1e-6)
        let dot = InkOutline.path([InkSample(CGPoint(x: 10, y: 10))], radius: 3, followsPressure: false).boundingBoxOfPath
        XCTAssertEqual(dot.minX, 7, accuracy: 1e-6, "one point is a dot")
        XCTAssertEqual(dot.width, 6, accuracy: 1e-6)
        XCTAssertEqual(dot.height, 6, accuracy: 1e-6)
        XCTAssertTrue(InkOutline.path([], radius: 3, followsPressure: false).isEmpty)
    }

    func testAStrokeStopsWhereItLeavesTheSheetAndAStillPressIsADot() {
        let sheet = CGRect(x: 0, y: 0, width: 100, height: 100)
        let line = [90, 96, 104, 98].map { InkSample(CGPoint(x: $0, y: 50)) }
        XCTAssertEqual(InkSample.within(sheet, line).map(\.point.x), [90, 96], "nor does it go on when it comes back")
        let trembling = [InkSample(CGPoint(x: 10, y: 10)), InkSample(CGPoint(x: 13, y: 12)), InkSample(CGPoint(x: 9, y: 10))]
        XCTAssertTrue(InkSample.isDot(trembling, within: 4))
        XCTAssertFalse(InkSample.isDot(trembling + [InkSample(CGPoint(x: 10, y: 14.5)), InkSample(CGPoint(x: 10, y: 10))], within: 4), "a line, though it ends where it began")
    }

    // MARK: - The eraser

    func testTheEraserCutsAStrokeWhereItPassesAndLeavesTheRest() throws {
        let line = (0...10).map { InkSample(CGPoint(x: Double($0) * 10, y: 0), pressure: 0.5) }
        let across = [CGPoint(x: 50, y: -20), CGPoint(x: 50, y: 20)]
        let pieces = try XCTUnwrap(InkSplit.pieces(line, radius: 1, path: across, reach: 5))
        XCTAssertEqual(pieces.count, 2, "a pass across the middle leaves both ends")
        XCTAssertLessThan(try XCTUnwrap(pieces.first?.last).point.x, 44)
        XCTAssertGreaterThan(try XCTUnwrap(pieces.last?.first).point.x, 56)
        XCTAssertEqual(pieces.first?.first?.point.x, 0)
        XCTAssertEqual(pieces.last?.last?.point.x, 100)

        XCTAssertNil(InkSplit.pieces(line, radius: 1, path: [CGPoint(x: 50, y: 40)], reach: 5), "a path that misses leaves the stroke alone")
        let along = [CGPoint(x: -10, y: 0), CGPoint(x: 110, y: 0)]
        XCTAssertEqual(InkSplit.pieces(line, radius: 1, path: along, reach: 5)?.count, 0, "a path along it takes all of it")
    }

    /// The eraser on a PDF's page rubs out as it moves (BUG-05): each move cuts at once from where the last left off, a
    /// piece cut again is replaced, and only the kept stroke goes when it lifts.
    func testThePdfEraserRubsOutAsItMovesAndThePressIsOneStep() throws {
        // A space of this page is one point; the stroke's half-thickness is a quarter point.
        let box = CGRect(x: 0, y: 0, width: 120, height: 200)
        let line = (0...10).map { (CGPoint(x: 10 + Double($0) * 10, y: 100), 0.5) }
        let stroke = try XCTUnwrap(DocumentStroke(id: "a", tool: "pen", colour: "carmine", size: 0.16, page: 1, box: box, points: line))
        let elsewhere = try XCTUnwrap(DocumentStroke(id: "b", tool: "pen", colour: "graphite", size: 0.16, page: 2, box: box, points: line))
        let kept = [stroke, elsewhere]
        XCTAssertEqual(stroke.samples(in: box).last?.point.x ?? 0, 110, accuracy: 1e-9)

        var eraser = PageEraser(page: 1, box: box, reach: 1)
        XCTAssertTrue(eraser.move(to: [CGPoint(x: 60, y: 90), CGPoint(x: 60, y: 110)], over: kept), "the first move takes what it passes")
        XCTAssertEqual(eraser.removed.map(\.id), ["a"])
        XCTAssertEqual(eraser.pieces.count, 2, "both ends are left")
        XCTAssertEqual(eraser.shown(kept).map(\.id), ["b"] + eraser.pieces.map(\.id), "the page shows the pieces at once, the other page as it was")
        XCTAssertTrue(eraser.pieces.allSatisfy { $0.colour == "carmine" && $0.page == 1 && $0.size == 0.16 })

        // Round below the line and up across the right-hand piece.
        let right = try XCTUnwrap(eraser.pieces.last?.id)
        XCTAssertTrue(eraser.move(to: [CGPoint(x: 60, y: 120), CGPoint(x: 90, y: 120), CGPoint(x: 90, y: 90)], over: kept))
        XCTAssertEqual(eraser.removed.map(\.id), ["a"], "only the kept stroke goes when it lifts")
        XCTAssertEqual(eraser.pieces.count, 3, "the right-hand piece is cut in two")
        XCTAssertFalse(eraser.pieces.contains { $0.id == right })
        XCTAssertFalse(eraser.move(to: [CGPoint(x: 90, y: 60)], over: kept), "a move over nothing takes nothing")
        XCTAssertFalse(eraser.move(to: [], over: kept))
        let saved = eraser.shown(kept)
        XCTAssertEqual(eraser.shown(saved).count, saved.count, "pieces already kept are not shown twice")

        // A fast move: neither point is near the line, the way between them crosses it.
        var fast = PageEraser(page: 1, box: box, reach: 1)
        XCTAssertFalse(fast.move(to: [CGPoint(x: 50, y: 60)], over: kept))
        XCTAssertTrue(fast.move(to: [CGPoint(x: 52, y: 140)], over: kept))
        XCTAssertEqual(fast.pieces.count, 2)
    }

    /// Undo takes a press of the eraser back whole: the pieces go, the strokes it cut come back, drawn once at the end.
    @MainActor
    func testUndoTakesAPressOfTheEraserBackWhole() async {
        var calls: [String] = []
        let press = InkStep(added: ["p1", "p2"], removed: [["id": "a"]])
        await press.undo(remove: "ink.remove", add: "ink.add") { call, request, draws in
            calls.append("\(call) \(request.keys.sorted().joined()) \(draws)")
        }
        XCTAssertEqual(calls, ["ink.remove ids false", "ink.add strokes true"])
        calls = []
        await InkStep(added: ["s"]).undo(remove: "ink.remove", add: "ink.add") { call, _, draws in calls.append("\(call) \(draws)") }
        XCTAssertEqual(calls, ["ink.remove true"], "a stroke written goes, drawn at once")
    }

    func testTheLineIsWalkedInShortStepsWithItsPressure() {
        let walked = InkSplit.densified([InkSample(.zero, pressure: 0), InkSample(CGPoint(x: 10, y: 0), pressure: 1)], step: 2.5)
        XCTAssertEqual(walked.map(\.point.x), [0, 2.5, 5, 7.5, 10])
        XCTAssertEqual(walked.map(\.pressure), [0, 0.25, 0.5, 0.75, 1])
        XCTAssertEqual(InkSplit.distance(from: CGPoint(x: 5, y: 3), to: [.zero, CGPoint(x: 10, y: 0)]), 3, accuracy: 1e-9)
        XCTAssertEqual(InkSplit.distance(from: CGPoint(x: 3, y: 4), to: [.zero]), 5, accuracy: 1e-9)
    }

    func testAPdfStrokesPointsCarryTheirPressure() {
        let stroke = DocumentStroke(id: "a", tool: "pen", colour: "graphite", size: 0.16, page: 1, u: 0, v: 0, points: [10, 0, 0.8, 20, 5, 0.2], pressure: 0.4)
        let box = CGRect(x: 0, y: 0, width: 120, height: 200)
        let samples = stroke.samples(in: box)
        XCTAssertEqual(samples.map(\.pressure), [0.4, 0.8, 0.2])
        XCTAssertEqual(samples.map(\.point), [CGPoint(x: 0, y: 200), CGPoint(x: 10, y: 200), CGPoint(x: 20, y: 195)])
        XCTAssertEqual(stroke.radius(in: box), 0.25, accuracy: 1e-9, "never thinner than a quarter point")
        XCTAssertEqual(stroke.radius(in: CGRect(x: 0, y: 0, width: 1200, height: 200)), 0.8, accuracy: 1e-9, "half its size in the page's spaces")
    }

    // MARK: - The Pencil's double tap and squeeze

    func testTheIPadsChoiceForTheDoubleTapIsKeptAndEveryPaletteOpensTheApps() {
        XCTAssertEqual(PencilGesture.action(for: .switchEraser), .eraser)
        XCTAssertEqual(PencilGesture.action(for: .switchPrevious), .previous)
        XCTAssertEqual(PencilGesture.action(for: .ignore), .nothing)
        XCTAssertEqual(PencilGesture.action(for: .showColorPalette), .palette)
        XCTAssertEqual(PencilGesture.action(for: .showInkAttributes), .palette)
        if #available(iOS 17.5, *) {
            XCTAssertEqual(PencilGesture.action(for: .showContextualPalette), .palette)
            XCTAssertEqual(PencilGesture.action(for: .runSystemShortcut), .nothing)
        }
    }

    /// E-paper-29: with no notes open for writing, and on a PDF, whose strokes come with #1304, the double tap changes nothing.
    @MainActor
    func testTheDoubleTapChangesNoTool() {
        let saved = PenMemory.saved()
        defer { PenMemory.keep(saved) }
        let score = ScoreController(mode: .select)
        let pdf = PdfController()
        pdf.attach(to: PDFView(frame: CGRect(x: 0, y: 0, width: 600, height: 800)))
        let tool = score.penModel.pen
        for action in [PencilGesture.Action.eraser, .previous, .palette] {
            score.ink.pencil.perform(action)
            pdf.ink.pencil.perform(action)
            XCTAssertEqual(score.penModel.pen, tool, "\(action)")
            XCTAssertFalse(score.penModel.penOn || pdf.penOn, "\(action)")
            XCTAssertFalse(score.ink.gesture.isEnabled || pdf.ink.gesture.isEnabled, "\(action)")
        }
    }
}
