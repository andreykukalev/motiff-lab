import XCTest

@testable import MotiffLab

/// The pen's state (v0.5.2, #495 UX-06): exactly one active tool, a thickness or an ink is a setting of that tool and
/// never switches tools, and each tool keeps its own settings. Every highlight of the pen palettes is read from it.
final class PenStateTests: XCTestCase {
    func testExactlyOneToolIsChosenAndTheEraserLeavesWhollyForThePencil() {
        var pen = PenState()
        XCTAssertEqual(pen.active, .pencil, "the pencil the first time")
        pen.choose(.eraser)
        XCTAssertEqual(ActiveTool.allCases.filter { pen.active == $0 }, [.eraser])
        XCTAssertNil(pen.width, "with the eraser no thickness shows as chosen")
        XCTAssertEqual(pen.stroke, .eraser)

        pen.choose(.pencil)
        XCTAssertEqual(ActiveTool.allCases.filter { pen.active == $0 }, [.pencil])
        XCTAssertEqual(pen.stroke, .pen(.graphite))
        XCTAssertEqual(pen.width, PenSizes.defaultWidth, "the pencil's")
    }

    func testAThicknessNeverSwitchesTheTool() {
        var pen = PenState()
        pen.choose(.eraser)
        pen.setWidth(2)
        XCTAssertEqual(pen.active, .eraser, "a thickness does not take the eraser back to the tool before")
        XCTAssertEqual(pen.pencil.width, PenSizes.defaultWidth, "and changes no other tool's thickness")
        XCTAssertEqual(pen.marker.width, PenSizes.defaultWidth)

        pen.choose(.marker)
        pen.setWidth(0)
        XCTAssertEqual(pen.active, .marker)
        XCTAssertEqual(pen.marker.width, 0)
        XCTAssertEqual(pen.pencil.width, PenSizes.defaultWidth, "the marker's thickness is its own")
        pen.setWidth(7)
        XCTAssertEqual(pen.marker.width, 0, "a thickness that does not exist changes nothing")
    }

    /// Beside «Фраза» the pencil's panel has the pencil's settings (canvas B-17), whatever is in hand.
    func testThePencilsSettingsAreChosenWithAnotherToolInHand() {
        var pen = PenState()
        pen.choose(.marker)
        pen.take(.width(2), of: .pencil)
        pen.take(.ink(.violet), of: .pencil)
        XCTAssertTrue(pen.has(.width(2), of: .pencil) && pen.has(.ink(.violet), of: .pencil))
        XCTAssertEqual(pen.inHand, .marker)
        XCTAssertEqual(pen.width, PenSizes.defaultWidth, "the marker's is as it was")
        XCTAssertEqual(PenState.colours(of: .pencil).count, ScoreController.Ink.allCases.count)
    }

    func testAnInkIsThePencilsAndNeverSwitchesTheTool() {
        var pen = PenState()
        pen.setInk(.violet)
        XCTAssertEqual(pen.stroke, .pen(.violet))
        pen.choose(.marker)
        pen.setInk(.carmine)
        XCTAssertEqual(pen.active, .marker, "an ink does not switch to the pencil")
        XCTAssertEqual(pen.stroke, .highlighter(.amber), "nor colour the marker")
        pen.setInk(MarkerInk.blue)
        XCTAssertEqual(pen.stroke, .highlighter(.blue), "which has its own colours")
        pen.choose(.pencil)
        XCTAssertEqual(pen.stroke, .pen(.carmine))
    }

    func testEachToolKeepsItsSettingsWhenAnotherIsChosen() {
        var pen = PenState()
        pen.setInk(.ochre)
        pen.setWidth(2)
        pen.choose(.marker)
        pen.setWidth(0)
        pen.setInk(.pink)
        pen.choose(.eraser)
        pen.choose(.pencil)
        XCTAssertEqual(pen.pencil, ToolSettings(width: 2, ink: .ochre))
        XCTAssertEqual(pen.width, 2)
        pen.choose(.marker)
        XCTAssertEqual(pen.marker, ToolSettings(width: 0, ink: .pink))
        XCTAssertEqual(pen.width, 0, "the marker's own thickness shows")
    }

    func testTheEraserAndThePreviousToolAreTheWaysBack() {
        var pen = PenState(active: .marker, previous: .eraser)
        pen.toggleEraser()
        XCTAssertEqual(pen.active, .eraser)
        pen.toggleEraser()
        XCTAssertEqual(pen.active, .marker, "the eraser again goes back to the tool before")
        pen.choosePrevious()
        XCTAssertEqual(pen.active, .eraser)
        pen.choosePrevious()
        XCTAssertEqual(pen.active, .marker)
        pen.choose(.marker)
        XCTAssertEqual(pen.previous, .eraser, "choosing the tool already chosen changes nothing")

        var lost = PenState(active: .eraser, previous: .eraser)
        lost.toggleEraser()
        XCTAssertEqual(lost.active, .pencil, "from the eraser with no other tool before, the pencil")
    }

    func testSettingsOutOfRangeAreTheMiddleOnes() {
        let pen = PenState(pencil: ToolSettings(width: 9, ink: .carmine), marker: ToolSettings(width: -1, ink: .forest))
        XCTAssertEqual(pen.pencil, ToolSettings(width: PenSizes.defaultWidth, ink: .carmine))
        XCTAssertEqual(pen.marker, ToolSettings(width: PenSizes.defaultWidth, ink: .forest))
    }

    /// The pen's tool and each tool's settings are kept on the device (#479 item 11), so PDF | Notes and opening a piece
    /// again keep what the player chose; what an iPad kept before UX-06 is read the same way.
    func testThePensStateIsKeptOnTheDeviceAndTheOldKeysStillRead() throws {
        let suite = "motiff.tests.pen"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertEqual(PenMemory.saved(in: defaults), PenState(), "the graphite pencil, medium, the first time")

        var pen = PenState()
        pen.setInk(.carmine)
        pen.setWidth(2)
        pen.choose(.marker)
        pen.setWidth(0)
        pen.setInk(.pink)
        pen.fill(.lay(.violet))
        PenMemory.keep(pen, in: defaults)
        pen.endFill()
        XCTAssertEqual(PenMemory.saved(in: defaults), pen, "the marker chosen, the pencil kept carmine and thick; a fill waiting is not kept, its colour is")

        defaults.removePersistentDomain(forName: suite)
        defaults.set("highlighter", forKey: PenMemory.toolKey)
        defaults.set("pen.forest", forKey: PenMemory.previousKey)
        defaults.set(2, forKey: PenMemory.penWidthKey)
        let old = PenMemory.saved(in: defaults)
        XCTAssertEqual(old.active, .marker)
        XCTAssertEqual(old.previous, .pencil)
        XCTAssertEqual(old.pencil, ToolSettings(width: 2, ink: .forest), "the ink of the tool before, as kept before UX-06")

        defaults.set("colour", forKey: PenMemory.toolKey)
        XCTAssertEqual(PenMemory.saved(in: defaults).active, .pencil, "the colour bars of an older version leave the tool before them")

        for tool in ActiveTool.allCases {
            XCTAssertEqual(PenMemory.tool(PenMemory.code(tool, ink: .ochre))?.tool, tool)
        }
        XCTAssertNil(PenMemory.tool("pen.gold"), "an ink the app does not have is not a tool")
        defaults.set(7, forKey: PenMemory.penWidthKey)
        XCTAssertEqual(PenMemory.savedWidth(highlighter: false, in: defaults), PenSizes.defaultWidth, "a thickness out of range is the middle one")
    }

    /// #1303: the fill is no tool; it is for one movement, in the colour laid last, and the eraser is left for it.
    func testTheFillLiesOverTheToolForOneMovement() {
        var pen = PenState()
        pen.fill()
        XCTAssertEqual(pen.filling, .lay(.pink), "pink the first time")
        XCTAssertEqual(pen.active, .pencil)
        XCTAssertNil(pen.width, "no thickness")
        pen.setWidth(0)
        XCTAssertEqual(pen.pencil.width, PenSizes.defaultWidth, "a thickness chosen there changes no tool's")
        pen.fill(.lay(.violet))
        pen.fill(.clear)
        XCTAssertEqual(pen.filling, .clear)
        pen.endFill()
        XCTAssertNil(pen.filling)
        XCTAssertEqual(pen.stroke, .pen(.graphite))
        pen.fill()
        XCTAssertEqual(pen.filling, .lay(.violet), "the colour laid last, not the taking off")
        pen.choose(.pencil)
        XCTAssertNil(pen.filling, "a tool taken, even the one in hand")
        pen.choose(.marker)
        pen.choose(.eraser)
        pen.fill()
        XCTAssertEqual(pen.active, .marker, "after it the stylus writes")
    }

    func testThePdfsPagesUndoAndRedoAsTheScoreDoes() {
        // #533 9: a PDF's history keeps the strokes it added whole, so Redo brings them back.
        var ink = InkHistory()
        ink.record(InkStep(added: ["p1"], strokes: [["id": "p1"]]))
        let undone = ink.undo()
        XCTAssertEqual(undone?.strokes.count, 1)
        XCTAssertTrue(ink.canRedo)
        XCTAssertEqual(ink.redo()?.added, ["p1"])
        XCTAssertFalse(ink.canRedo)
    }

    func testChoosingThePenAlwaysWritesWithTheLastInkAndThickness() {
        // v0.6.4 (Andrei): erase, go to Select, choose the Pen again: it writes, in the ink and thickness it had.
        var pen = PenState()
        pen.setInk(ScoreController.Ink.forest)
        pen.setWidth(0)
        pen.choose(.eraser)
        pen.writeOnChoosing()
        XCTAssertEqual(pen.active, .pencil)
        XCTAssertEqual(pen.stroke, .pen(.forest))
        XCTAssertEqual(pen.pencil.width, 0)
        // From the marker to the eraser: back to the marker.
        pen.choose(.marker)
        pen.choose(.eraser)
        pen.writeOnChoosing()
        XCTAssertEqual(pen.active, .marker)
        // A writing tool stays as it is.
        pen.writeOnChoosing()
        XCTAssertEqual(pen.active, .marker)
        // The eraser with no writing tool before it: the pencil.
        var fresh = PenState(active: .eraser, previous: .eraser)
        fresh.writeOnChoosing()
        XCTAssertEqual(fresh.active, .pencil)
    }


    /// #1135: what the capsule takes in hand, and what its pencil's button goes back to.
    func testWhatIsInHandIsOneOfTheFour() {
        var pen = PenState()
        for hand in PenState.Hand.allCases {
            pen.take(hand)
            XCTAssertEqual(pen.inHand, hand)
        }
        XCTAssertEqual(pen.writing, .marker, "the last that writes, under the fill and before the eraser")
        pen.take(.fill)
        XCTAssertEqual(pen.filling, .lay(.pink))
        pen.fill(.clear)
        pen.take(.fill)
        XCTAssertEqual(pen.filling, .clear, "in hand already: as it is")
        pen.take(.eraser)
        XCTAssertNil(pen.filling)
        XCTAssertEqual(pen.writing, .marker)
        XCTAssertEqual(PenState(active: .eraser, previous: .eraser).writing, .pencil)
    }
}
