import UIKit
import XCTest

@testable import MotiffLab

/// The stylus' palette over the notes of a piece (StylusPalette with ScoreStylus and the pen; #1303): what its opening and closing
/// leave of the touch that did it, and its «назад».
@MainActor
final class ScorePaletteTests: XCTestCase {
    /// A page that keeps every stroke in the first bar and whose eraser takes the one kept last.
    @MainActor
    private final class Page: ScorePage {
        private var kept: [String: Any]?

        func run(_ command: PageCommand, _ argument: Any?) async throws -> Any? {
            if command == .rubEnd { return ["removed": [kept].compactMap { $0 }, "added": [[String: Any]]()] }
            guard command == .anchor else { return nil }
            let mark: [String: Any] = ["id": "s1", "tool": "pen", "colour": "graphite", "size": 0.16, "bar": 0, "u": 0.1, "v": 1.0, "points": [2.0, 0.0, 0.5], "pressure": 0.5]
            kept = mark
            return mark
        }

        func post(_ command: PageCommand, _ argument: Any) {}
    }

    private let page = Page()
    private let saved = PenMemory.saved()

    override func tearDown() async throws {
        PenMemory.keep(saved)
    }

    /// The notes of the example piece, open for writing with the pencil.
    private func notes() async throws -> ScoreController {
        let example = try XCTUnwrap(OpenPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        addTeardownBlock { _ = MusicCore.close(piece: piece.id) }
        let score = ScoreController(mode: .select)
        score.scorePage = page
        score.show(piece)
        score.shown = true
        await comes { score.penModel.penOn }
        score.penModel.pen.choose(.pencil)
        return score
    }

    /// Waits for `holds`, which must come.
    private func comes(_ holds: @escaping () -> Bool, line: UInt = #line) async {
        await until(5, holds)
        XCTAssertTrue(holds(), line: line)
    }

    func testTheTipHeldOpensThePaletteAndItsTouchWritesNothing() async throws {
        let score = try await notes(), palette = score.stylus.palette, tip = StylusPalette.Tip(at: CGPoint(x: 300, y: 200), barrel: 45)
        palette.came(to: tip)
        palette.moved(to: CGPoint(x: 340, y: 200), still: false)
        try await Task.sleep(for: .seconds(PolkaStylusMeasure.paletteHold + 0.2))
        XCTAssertNil(palette.open, "a stroke begun at once")
        palette.came(to: tip)
        await comes { palette.open == tip }
        XCTAssertNil(score.ink.style(CGPoint(x: 300, y: 200)), "the touch is no stroke, so there is no dot")
        palette.left()
        XCTAssertNotNil(score.ink.style(CGPoint(x: 300, y: 200)))
        XCTAssertNotNil(palette.open, "it stays once the stylus has lifted")
    }

    /// E-stylus-32, E-stylus-33: a dot beside the open palette only closes it, and what a press rubbed out before it was none comes back.
    func testADotBesideThePaletteLeavesNothingAndAPressThatIsNoneTakesNothing() async throws {
        let score = try await notes(), stylus = score.stylus, dot = InkSample(CGPoint(x: 90, y: 90)), tip = StylusPalette.Tip(at: CGPoint(x: 90, y: 90))
        stylus.palette.squeezed(at: tip)
        stylus.palette.came(to: tip)
        stylus.wrote([dot])
        await score.penModel.keepLast()
        XCTAssertFalse(score.penModel.canUndo)
        stylus.palette.left()
        stylus.palette.came(to: tip)
        stylus.palette.left()
        stylus.wrote([dot])
        await score.penModel.keepLast()
        let written = await score.inkIds()
        XCTAssertEqual(written.count, 1, "a dot with the palette closed is one")
        score.penModel.pen.choose(.eraser)
        stylus.rubbed([dot.point], reach: 6, lifted: false)
        score.ink.unrubbed()
        await score.penModel.keepLast()
        let there = await score.inkIds()
        XCTAssertEqual(there, written)
        stylus.palette.squeezed(at: tip)
        stylus.palette.came(to: tip)
        stylus.rubbed([dot.point], reach: 6, lifted: false, press: [dot])
        stylus.rubbed([], reach: 6, lifted: true, press: [dot])
        await score.penModel.keepLast()
        let kept = await score.inkIds()
        XCTAssertEqual(kept, written, "the eraser's dot only closes the palette too")
        stylus.rubbed([dot.point], reach: 6, lifted: true, press: [dot, InkSample(CGPoint(x: 140, y: 90))])
        await score.penModel.keepLast()
        let left = await score.inkIds()
        XCTAssertEqual(left, [], "a line of it rubs out")
    }

    /// E-stylus-37: the sheet that goes to a step for «назад» leaves the palette open, the musician's own turn closes it.
    func testThePaletteStaysWhileItsBackLeadsTheSheet() async throws {
        let score = try await notes(), palette = score.stylus.palette
        palette.squeezed(at: StylusPalette.Tip())
        palette.sheetGoes()
        score.handle(.pages(first: 3, last: 3, count: 9))
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertNotNil(palette.open)
        palette.came(to: StylusPalette.Tip())
        palette.left()
        palette.squeezed(at: StylusPalette.Tip())
        score.handle(.pages(first: 4, last: 4, count: 9))
        await comes { palette.open == nil }
    }
}
