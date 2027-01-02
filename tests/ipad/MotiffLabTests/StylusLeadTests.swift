import XCTest

@testable import MotiffLab

/// What the stylus leads instead of writing and when the rings it leads by show (StylusLead, PlaceRings; behavior.md, 4.11.9;
/// #1302, #1434). What the page then does is tests/pages/label-carry.mjs.
@MainActor
final class StylusLeadTests: XCTestCase {
    private let page = RecordingScorePage()
    private var led: [String] = []
    private let saved = PenMemory.saved()

    override func tearDown() async throws {
        PenMemory.keep(saved)
    }

    /// A score with the end's ring at (300, 200) and a label's touch target round (100, 100), where the page finds its word.
    private func made() -> ScoreController {
        let score = ScoreController(mode: .select)
        score.scorePage = page
        page.answer = true
        page.called = { [weak self] command, argument in
            guard command == .lead, let told = argument as? [String: Any] else { return }
            self?.led.append("\(told["what"] ?? "") \(told["step"] ?? "")")
        }
        score.ink.handles = { [CGPoint(x: 300, y: 200)] }
        score.handle(.labelSpots([LabelSpot(place: 240..<1680, target: CGRect(x: 80, y: 80, width: 60, height: 44))]))
        score.penModel.pen.choose(.pencil)
        return score
    }

    func testAnEdgeIsTakenByItsRingWhileItShows() {
        let score = made(), lead = score.stylus.lead
        XCTAssertFalse(lead.takes(CGPoint(x: 300, y: 200)), "no ring shows: the stylus writes over the edge")
        score.stylus.rings.come()
        XCTAssertTrue(lead.takes(CGPoint(x: 300 + PolkaStylusMeasure.edge / 2, y: 200)))
        XCTAssertFalse(lead.takes(CGPoint(x: 301 + PolkaStylusMeasure.edge / 2, y: 200)))
        lead.came(to: CGPoint(x: 300, y: 200))
        lead.moved(to: CGPoint(x: 400, y: 200), still: false)
        XCTAssertTrue(lead.takes(CGPoint(x: 900, y: 900)), "the whole stroke is no stroke")
        lead.left(at: CGPoint(x: 400, y: 200), lifted: true)
        XCTAssertEqual(led, ["edge down", "edge move", "edge up"])
        XCTAssertNil(lead.what)
    }

    /// 4.11.9, «Слои»: with the fill in hand a dot on the paper takes the panels away and fills nothing; with nothing to take away it fills.
    func testADotOfTheFillTakesThePanelsAwayAndThenFills() async {
        let score = made(), lead = score.stylus.lead, panels = PolkaPanelsAway(), at = CGPoint(x: 500, y: 300)
        score.stylus.panel.follow(panels) { true } turn: { _ in } again: { {} }
        score.penModel.pen.take(.fill)
        lead.came(to: at)
        lead.left(at: at, lifted: true, dot: true)
        await until(5) { self.led.count == 2 }
        XCTAssertTrue(panels.away)
        XCTAssertEqual(led, ["fill down", "fill cancel"])
        lead.came(to: at)
        lead.left(at: at, lifted: true, dot: true)
        XCTAssertEqual(led.suffix(2), ["fill down", "fill up"])
    }

    func testAWordIsTakenOnceHeldAndAQuickStrokeThroughItWrites() async throws {
        let score = made(), lead = score.stylus.lead
        let word = CGPoint(x: 100, y: 100)
        lead.came(to: word)
        lead.moved(to: CGPoint(x: 140, y: 100), still: false)
        try await Task.sleep(for: .seconds(PolkaBehavior.labelHold + 0.2))
        lead.left(at: CGPoint(x: 160, y: 100), lifted: true)
        XCTAssertEqual(led, [], "a stroke")
        lead.came(to: word)
        lead.moved(to: CGPoint(x: 101, y: 100), still: true)
        await until(5) { lead.what == .label }
        lead.moved(to: CGPoint(x: 500, y: 100), still: false)
        lead.left(at: CGPoint(x: 500, y: 100), lifted: false)
        XCTAssertEqual(led, ["label down", "label move", "label cancel"])
        score.penModel.pen.choose(.eraser)
        lead.came(to: word)
        try await Task.sleep(for: .seconds(PolkaBehavior.labelHold + 0.2))
        XCTAssertNil(lead.what, "the eraser rubs out")
    }

    /// The target is larger than the word: whether the word is there only the page says.
    func testAStrokeHeldBesideTheWordWrites() async throws {
        let score = made(), lead = score.stylus.lead
        page.answer = false
        lead.came(to: CGPoint(x: 100, y: 84))
        await until(5) { !self.led.isEmpty }
        try await Task.sleep(for: .seconds(0.05))
        lead.moved(to: CGPoint(x: 200, y: 84), still: false)
        XCTAssertNil(lead.what)
        XCTAssertFalse(lead.takes(CGPoint(x: 200, y: 84)), "the stroke is kept")
        lead.left(at: CGPoint(x: 200, y: 84), lifted: true)
        XCTAssertEqual(led, ["label down"], "asked once, and nothing led")
    }

    func testTheRingsShowForAWhileAndWithThePlacesPanel() async throws {
        let score = made(), rings = score.stylus.rings
        XCTAssertFalse(score.placeHandles)
        score.selectionModel.chose.send()
        XCTAssertTrue(score.placeHandles, "a place just chosen")
        score.stylus.soundStarts()
        XCTAssertFalse(score.placeHandles)
        score.handle(.edgeTouched)
        XCTAssertTrue(score.placeHandles, "a finger touched the edge")
        rings.panelOpen = true
        rings.go()
        XCTAssertTrue(score.placeHandles, "the panel keeps them")
        rings.panelOpen = false
        XCTAssertFalse(score.placeHandles)

        let brief = PlaceRings(stays: 0.05)
        brief.follow(score)
        brief.come()
        XCTAssertTrue(score.placeHandles)
        await until(5) { !score.placeHandles }
        XCTAssertFalse(score.placeHandles, "their time is over")
    }

    func testUnderARestingPalmAnEdgeTouchedBringsNoRings() {
        let score = made()
        score.ink.hold(true, pencil: true)
        score.handle(.edgeTouched)
        XCTAssertFalse(score.placeHandles)
        score.ink.hold(false, pencil: true)
    }
}
