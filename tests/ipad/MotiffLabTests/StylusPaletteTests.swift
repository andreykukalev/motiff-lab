import UIKit
import XCTest

@testable import MotiffLab

/// The palette at the stylus' tip (StylusPalette; canvas ST-05…ST-07, ST-15, ST-21; #1303): what opens and closes it, and what its
/// buttons do to the pen. Where its arcs stand is PaletteArcTests'.
@MainActor
final class StylusPaletteTests: XCTestCase {
    private let page = RecordingScorePage()
    private let saved = PenMemory.saved()

    override func tearDown() async throws {
        PenMemory.keep(saved)
    }

    private func made() -> ScoreController {
        let score = ScoreController(mode: .select)
        score.scorePage = page
        score.penModel.pen = PenState()
        return score
    }

    private let tip = StylusPalette.Tip(at: CGPoint(x: 300, y: 200), barrel: 45)

    func testTheTipHeldOpensItAndTheTouchWritesNothing() async {
        let score = made(), palette = score.stylus.palette
        score.penModel.penOn = true
        palette.came(to: tip)
        await until(5) { palette.open != nil }
        XCTAssertEqual(palette.open, tip)
        XCTAssertTrue(palette.took, "the touch is no stroke, so there is no dot")
        XCTAssertNil(score.ink.style(CGPoint(x: 300, y: 200)))
        palette.left()
        XCTAssertFalse(palette.took)
        XCTAssertNotNil(palette.open, "it stays once the stylus has lifted")
    }

    func testAStrokeBegunAtOnceOpensNothing() async throws {
        let score = made(), palette = score.stylus.palette
        score.penModel.penOn = true
        palette.came(to: tip)
        palette.moved(to: CGPoint(x: 320, y: 200), still: false)
        try await Task.sleep(for: .seconds(PolkaStylusMeasure.paletteHold + 0.2))
        XCTAssertNil(palette.open)
        palette.squeezed(at: StylusPalette.Tip())
        XCTAssertEqual(palette.open?.at, CGPoint(x: 320, y: 200), "the tip unknown: where it last wrote")
        palette.close()
        score.penModel.penOn = false
        palette.came(to: tip)
        try await Task.sleep(for: .seconds(PolkaStylusMeasure.paletteHold + 0.2))
        XCTAssertNil(palette.open, "not where the stylus does not write")
    }

    /// ST-15: a second squeeze, the stylus or a finger beside it, another sheet and the time close it.
    func testItGoes() async {
        let palette = made().stylus.palette
        palette.squeezed(at: tip)
        palette.squeezed(at: tip)
        XCTAssertNil(palette.open, "squeezed again")
        palette.squeezed(at: tip)
        palette.came(to: tip)
        XCTAssertNil(palette.open)
        XCTAssertTrue(palette.closedByStroke, "a dot there only closes it")
        palette.left()
        XCTAssertFalse(palette.takes(.blank), "closed, a finger's touch is the page's")
        palette.squeezed(at: tip)
        XCTAssertTrue(palette.takes(.blank))
        XCTAssertNil(palette.open)
        palette.squeezed(at: tip)
        palette.sheetChanged()
        XCTAssertNil(palette.open)
        let brief = StylusPalette(stays: 0.05)
        brief.squeezed(at: tip)
        await until(5) { brief.open == nil }
        XCTAssertNil(brief.open, "its time is over")
    }

    func testAToolStaysAndAColourAThicknessAndTheEraserCloseIt() {
        let score = made(), palette = score.stylus.palette, pen = score.penModel
        palette.squeezed(at: tip)
        XCTAssertEqual(palette.choices, ScoreController.Ink.allCases.map(StylusPalette.Choice.ink))
        XCTAssertTrue(palette.isChosen(.pencil) && palette.isChosen(.ink(.graphite)))
        palette.press(.pencil)
        XCTAssertEqual(palette.choices, [.width(0), .width(1), .width(2)], "its second touch")
        palette.press(.pencil)
        XCTAssertFalse(palette.widths, "and back to the colours")
        palette.press(.marker)
        XCTAssertEqual(palette.choices, MarkerInk.allCases.map(StylusPalette.Choice.marker))
        XCTAssertNotNil(palette.open)
        palette.press(.marker(.blue))
        XCTAssertNil(palette.open)
        XCTAssertEqual(pen.pen.stroke, .highlighter(.blue))
        palette.squeezed(at: tip)
        palette.press(.marker)
        palette.press(.width(2))
        XCTAssertNil(palette.open)
        XCTAssertEqual(pen.pen.marker.width, 2)
        palette.squeezed(at: tip)
        XCTAssertFalse(palette.widths, "it opens with the colours")
        palette.press(.eraser)
        XCTAssertNil(palette.open)
        XCTAssertEqual(pen.tool, .eraser)
        palette.squeezed(at: tip)
        XCTAssertEqual(palette.choices, [], "the eraser has nothing to choose")
    }

    func testTheFillTakesTheLastColourAtOnceAndAnotherByItsCircle() {
        let score = made(), palette = score.stylus.palette, pen = score.penModel
        palette.squeezed(at: tip)
        palette.press(.fill)
        XCTAssertNotNil(palette.open)
        XCTAssertEqual(pen.pen.filling, .lay(.pink))
        XCTAssertTrue(palette.isChosen(.fill))
        XCTAssertFalse(palette.isChosen(.pencil))
        XCTAssertEqual(palette.choices, HighlightInk.allCases.map(StylusPalette.Choice.fill) + [.noFill])
        palette.press(.noFill)
        XCTAssertNil(palette.open)
        XCTAssertEqual(pen.pen.filling, .clear)
        palette.squeezed(at: tip)
        palette.press(.pencil)
        XCTAssertNil(pen.pen.filling, "a tool in its place")
        XCTAssertFalse(palette.widths, "its first touch")
    }

    /// The fill's movement leads the page in its colour, and one called off meanwhile fills nothing.
    func testTheFillLeadsThePageInItsColour() {
        let score = made(), lead = score.stylus.lead
        var led: [String] = []
        page.called = { command, argument in
            guard command == .lead, let told = argument as? [String: Any] else { return }
            led.append("\(told["what"] ?? "") \(told["step"] ?? "") \(told["colour"] ?? "")")
        }
        score.penModel.pen.fill(.lay(.blue))
        XCTAssertTrue(lead.takes(CGPoint(x: 5, y: 5)), "from anywhere")
        lead.came(to: CGPoint(x: 5, y: 5))
        lead.left(at: CGPoint(x: 90, y: 5), lifted: true)
        lead.came(to: CGPoint(x: 5, y: 5))
        score.penModel.pen.endFill()
        lead.left(at: CGPoint(x: 90, y: 5), lifted: true)
        XCTAssertEqual(led, ["fill down blue", "fill up blue", "fill down blue", "fill cancel "])
    }

    func testTheHintComesOnceAfterTheVeryFirstStrokeUnlessThePaletteIsKnown() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "StylusHintTests"))
        defaults.removePersistentDomain(forName: "StylusHintTests")
        let first = StylusHint(defaults: defaults, stays: 0.05)
        first.squeezes = true
        first.wrote()
        XCTAssertEqual(first.shows, .squeeze)
        await until(5) { first.shows == nil }
        XCTAssertNil(first.shows)
        first.wrote()
        XCTAssertNil(first.shows, "once on this iPad")
        defaults.removePersistentDomain(forName: "StylusHintTests")
        let plain = StylusHint(defaults: defaults)
        plain.wrote()
        XCTAssertEqual(plain.shows, .hold, "no squeeze to speak of")
        plain.known()
        XCTAssertNil(plain.shows)
        defaults.removePersistentDomain(forName: "StylusHintTests")
        let knows = StylusHint(defaults: defaults)
        knows.known()
        knows.wrote()
        XCTAssertNil(knows.shows, "whoever opened the palette knows")
    }

    /// Every button and colour has its words in both languages, and each step its telling.
    func testAllOfItIsNamed() {
        let kinds = InkStep.Kind.allCases.flatMap { ["back.\($0.rawValue)", "again.\($0.rawValue)"] }
        let keys = StylusPalette.Item.allCases.map { $0 == .eraser ? "rubber" : $0.rawValue } + ScoreController.Ink.allCases.map { "ink.\($0.rawValue)" }
            + (MarkerInk.allCases.map(\.rawValue) + HighlightInk.allCases.map(\.rawValue) + ["none"]).map { "light.\($0)" }
            + PenSizes.pen.indices.map { "width.\($0)" } + StylusHint.Way.allCases.map { "hint.\($0.rawValue)" } + kinds.map { "told.\($0)" }
        for language in ["ru", "en"] {
            let text = UIText(language: language)
            for key in keys { XCTAssertFalse(text["polkaPiece.stylus.\(key)"].contains("polkaPiece"), "\(language) \(key)") }
            for hand in WritingHand.allCases { XCTAssertFalse(text["polkaSettings.hand.\(hand.rawValue)"].contains("polkaSettings"), "\(language) \(hand)") }
        }
    }
}
