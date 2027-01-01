import UIKit
import XCTest

@testable import MotiffLab

/// The palette at the stylus' tip (StylusPalette; canvas ST-05…ST-07, ST-15, ST-21; #1303): what opens and closes it, and what its
/// buttons do to the pen. Where its arcs stand is PaletteArcTests'.
@MainActor
final class StylusPaletteTests: XCTestCase {
    private let page = RecordingScorePage()
    private let saved = PenMemory.saved()
    /// The palette holds its score weakly.
    private var score: ScoreController?

    override func tearDown() async throws {
        PenMemory.keep(saved)
    }

    private func made() -> ScoreController {
        let score = ScoreController(mode: .select)
        score.scorePage = page
        score.penModel.pen = PenState()
        self.score = score
        return score
    }

    private let tip = StylusPalette.Tip(at: CGPoint(x: 300, y: 200), barrel: 45)

    func testTheTipUnknownItOpensWhereTheStylusLastWrote() {
        let palette = made().stylus.palette
        palette.came(to: tip)
        palette.moved(to: CGPoint(x: 320, y: 200), still: false)
        palette.left()
        palette.squeezed(at: StylusPalette.Tip())
        XCTAssertEqual(palette.open?.at, CGPoint(x: 320, y: 200))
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
        XCTAssertTrue(palette.onlyClosed([InkSample(CGPoint(x: 300, y: 200)), InkSample(CGPoint(x: 302, y: 200))]), "a dot there only closes it")
        XCTAssertFalse(palette.onlyClosed([InkSample(CGPoint(x: 300, y: 200)), InkSample(CGPoint(x: 330, y: 200))]), "a stroke stays")
        palette.left()
        XCTAssertFalse(palette.takes(.blank), "closed, a finger's touch is the page's")
        palette.squeezed(at: tip)
        XCTAssertTrue(palette.takes(.blank))
        XCTAssertNil(palette.open)
        palette.squeezed(at: tip)
        XCTAssertTrue(palette.takes(.placeMark(960..<1920)), "a place's name under the finger is not chosen")
        palette.squeezed(at: tip)
        XCTAssertTrue(palette.takes(.noteMarker("n")), "nor a note's sign opened")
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
        XCTAssertNil(pen.drawing, "opened alone it turns nothing on")
        palette.press(.pencil)
        XCTAssertEqual(pen.drawing, .pencil)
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

    /// Andrei, 31 December: what the palette chooses to write with turns the pencil on, once; the fill waits for one movement without it.
    func testAToolOrAColourTurnsThePencilOnAndTheFillDoesNot() {
        for (press, hand) in [(StylusPalette.Choice.ink(.carmine), PenState.Hand.pencil), (.width(2), .pencil), (.fill(.blue), nil), (.noFill, nil)] as [(StylusPalette.Choice, PenState.Hand?)] {
            let score = made(), palette = score.stylus.palette
            var turned = 0
            palette.turnsOn = { turned += 1 }
            palette.squeezed(at: tip)
            palette.press(press)
            XCTAssertEqual(score.penModel.drawing, hand, "\(press)")
            XCTAssertEqual(turned, hand == nil ? 0 : 1, "\(press)")
        }
        let score = made(), palette = score.stylus.palette
        var turned = 0
        palette.turnsOn = { turned += 1 }
        palette.press(.fill)
        XCTAssertNil(score.penModel.drawing)
        palette.press(.eraser)
        XCTAssertEqual(score.penModel.drawing, .eraser)
        palette.press(.marker)
        XCTAssertEqual(score.penModel.drawing, .marker)
        XCTAssertEqual(turned, 1)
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

    /// «Место» (ST-10): over what is in hand, the eraser too, for one movement; a tool taken or its × calls it off.
    func testThePlaceIsChosenByOneMovementAndTheToolStays() {
        let score = made(), palette = score.stylus.palette, pen = score.penModel, lead = score.stylus.lead
        var led: [String] = []
        page.called = { command, argument in
            guard command == .lead, let told = argument as? [String: Any] else { return }
            led.append("\(told["what"] ?? "") \(told["step"] ?? "")")
        }
        pen.pen.choose(.eraser)
        palette.squeezed(at: tip)
        palette.press(.place)
        XCTAssertNil(palette.open)
        XCTAssertTrue(pen.pen.placing)
        palette.squeezed(at: tip)
        XCTAssertTrue(palette.isChosen(.place))
        XCTAssertFalse(palette.isChosen(.eraser))
        XCTAssertEqual(palette.choices, [])
        palette.close()
        XCTAssertTrue(lead.takes(CGPoint(x: 5, y: 5)), "from anywhere")
        lead.came(to: CGPoint(x: 5, y: 5))
        lead.left(at: CGPoint(x: 90, y: 5), lifted: true)
        XCTAssertFalse(score.stylus.takes(.chosen(["led": true], start: 0, end: 480)))
        XCTAssertFalse(pen.pen.placing)
        XCTAssertEqual(pen.tool, .eraser, "in hand as before")
        pen.pen.place()
        lead.came(to: CGPoint(x: 5, y: 5))
        pen.pen.endPlacing()
        lead.left(at: CGPoint(x: 90, y: 5), lifted: true)
        XCTAssertEqual(led, ["place down", "place up", "place down", "place cancel"])
        pen.pen.place()
        palette.squeezed(at: tip)
        palette.press(.pencil)
        XCTAssertFalse(pen.pen.placing, "a tool in its place")
        XCTAssertEqual(palette.choices, ScoreController.Ink.allCases.map(StylusPalette.Choice.ink), "its first touch")
    }

    func testAPlaceTakesTheWaitingFillAwayButNotTheCapsules() {
        let pen = made().penModel
        pen.pen.fill()
        pen.takePlace()
        XCTAssertNil(pen.pen.filling)
        pen.draw(with: .fill)
        pen.takePlace()
        XCTAssertEqual(pen.pen.inHand, .fill)
        pen.pen.endPlacing()
        XCTAssertEqual(pen.pen.filling, .lay(.pink), "the capsule goes on filling")
    }

    /// «Заметка» asks for the bar under the tip, a point it takes from the palette's opening.
    func testTheNoteIsAskedAtTheTip() {
        let palette = made().stylus.palette
        var asked: [CGPoint?] = []
        palette.note = { asked.append($0) }
        palette.squeezed(at: tip)
        palette.press(.note)
        XCTAssertNil(palette.open)
        XCTAssertEqual(asked, [tip.at])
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
        let keys = StylusPalette.Item.allCases.map { $0 == .eraser ? "rubber" : $0.rawValue } + ["lead", "lead.close", "place.close"] + ScoreController.Ink.allCases.map { "ink.\($0.rawValue)" }
            + (MarkerInk.allCases.map(\.rawValue) + HighlightInk.allCases.map(\.rawValue) + ["none"]).map { "light.\($0)" }
            + PenSizes.pen.indices.map { "width.\($0)" } + StylusHint.Way.allCases.map { "hint.\($0.rawValue)" } + kinds.map { "told.\($0)" }
        for language in ["ru", "en"] {
            let text = UIText(language: language)
            for key in keys { XCTAssertFalse(text["polkaPiece.stylus.\(key)"].contains("polkaPiece"), "\(language) \(key)") }
            for hand in WritingHand.allCases.map(\.rawValue) + HandSize.allCases.map(\.rawValue) + ["size"] {
                for key in [hand, "\(hand).detail"] { XCTAssertFalse(text["polkaSettings.hand.\(key)"].contains("polkaSettings"), "\(language) \(key)") }
            }
        }
    }
}
