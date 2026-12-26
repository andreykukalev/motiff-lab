import XCTest

@testable import MotiffLab

/// «Ноты крупно» (2.0 build 1.30, canvas IN-11): the place on as many lines as fill the screen, never smaller than the
/// piece's own notes; «−» and «+» go to the next size, which stays until «Авто».
@MainActor
final class LargeNotesTests: XCTestCase {
    /// Lines of equal bars, 300 wide each, with no opening.
    private func lines(_ bars: Int, widest: Double) -> [LargeLines.Size] {
        LargeLines(BarWidths(bars: Array(repeating: BarWidths.Bar(width: 300, closest: 0), count: bars), opening: 0), sides: 80, widest: widest).sizes
    }

    func testTheSizesGoFromThePiecesOwnToOneBarInALine() {
        XCTAssertEqual(lines(4, widest: 5000).map(\.starts), [[0], [0, 2], [0, 1, 2, 3]], "three lines of four bars are no larger than two")
        XCTAssertEqual(lines(4, widest: 5000).map(\.width), [1280, 680, 380])
        XCTAssertEqual(lines(20, widest: 1900).prefix(2).map(\.starts), [[0, 5, 10, 15], [0, 5, 10, 15]])
        XCTAssertEqual(lines(20, widest: 1900).prefix(2).map(\.width), [1900, 1580], "the piece's own size, and the first larger")
        XCTAssertEqual(lines(1, widest: 300), [LargeLines.Size(starts: [0], width: 300)], "a bar wider than the page is pressed on it")
    }

    private var piece: Int32 = 0

    override func setUp() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        piece = Int32(try XCTUnwrap(facadeObject(MusicCore.open(fileName: example.fileName, data: example.data, request: nil)))["piece"] as? Int ?? 0)
        XCTAssertGreaterThan(piece, 0)
    }

    override func tearDown() async throws {
        MusicCore.close(piece: piece)
    }

    /// The bars of Für Elise laid out for a card, and the height they take on it in its pixels.
    private func large(_ bars: ClosedRange<Int>, on card: CardLayout, _ size: LargeSize = .auto) throws -> (notes: LargeNotes, height: Double) {
        let notation = Engraver.cardNotation(piece: piece, firstBar: bars.lowerBound, lastBar: bars.upperBound)
        let notes = try notation.flatMap { LargeNotes.engrave($0, on: card, size: size, language: "en") }.get()
        XCTAssertEqual(notes.engraving.pages.count, 1)
        let page = try XCTUnwrap(Engraver.viewBox(notes.engraving.pages[0]))
        XCTAssertEqual(notes.engraving.pages[0].components(separatedBy: "class=\"system\"").count - 1, notes.fit.lines, "on the lines told")
        return (notes, page.height / page.width * card.width)
    }

    func testFourBarsFillTheScreenOnSeveralLines() throws {
        let card = try CardFixture.card(height: 890)
        let (notes, height) = try large(5...8, on: card)
        XCTAssertGreaterThan(notes.fit.lines, 1)
        XCTAssertLessThanOrEqual(height, card.height, "the whole place in view")
        XCTAssertGreaterThan(height, card.height * 0.8, "no empty half")
        XCTAssertGreaterThan(notes.fit.scale, card.width / card.widest * 1.5, "clearly larger than on the piece's pages")
    }

    func testALowRoomTakesFewerLines() throws {
        let high = try large(5...8, on: CardFixture.card(height: 890)).notes.fit
        let low = try large(5...8, on: CardFixture.card(height: 400)).notes.fit
        XCTAssertLessThan(low.lines, high.lines)
        XCTAssertLessThan(low.scale, high.scale)
    }

    func testALongPlaceIsNoSmallerThanTheNotesAndScrolls() throws {
        let card = try CardFixture.card(height: 890)
        let (notes, height) = try large(5...44, on: card)
        XCTAssertEqual(notes.fit.scale, card.width / card.widest, accuracy: 0.001, "the piece's own size")
        XCTAssertGreaterThan(height, card.height, "the rest scrolls")
        XCTAssertNil(notes.fit.smaller)
        XCTAssertNotNil(notes.fit.larger)
    }

    func testTheNextSizeIsLargerAndAnotherPlaceKeepsIt() throws {
        let card = try CardFixture.card(height: 890)
        let auto = try large(5...12, on: card).notes.fit
        let larger = try XCTUnwrap(auto.larger)
        let held = try large(5...12, on: card, .held(larger)).notes.fit
        XCTAssertEqual(held.scale, larger, accuracy: 0.001)
        XCTAssertLessThan(try XCTUnwrap(held.smaller), held.scale)
        let next = try large(13...20, on: card, .held(larger)).notes.fit
        XCTAssertEqual(next.scale, larger, accuracy: 0.001, "another place at the size held")
    }

    /// The buttons ask for the card once each, and only where there is another size.
    func testTheButtonsHoldASizeAndAutoFitsAgain() throws {
        let model = LargeNotesModel()
        var asked = 0
        model.changed = { asked += 1 }
        model.grow()
        XCTAssertEqual(asked, 0, "nothing is shown yet")
        model.show(LargeNotes.Fit(scale: 1, lines: 2, smaller: nil, larger: 1.5))
        model.shrink()
        XCTAssertEqual(model.size, .auto, "no smaller size")
        model.grow()
        XCTAssertEqual(model.size, .held(1.5))
        model.fitAgain()
        model.fitAgain()
        XCTAssertEqual(model.size, .auto)
        XCTAssertEqual(asked, 2)
        let card = try CardFixture.card(height: 890)
        model.open(card)
        XCTAssertEqual(asked, 2, "who opens the card engraves it")
        model.take(card)
        XCTAssertEqual(asked, 2, "the same room")
        model.take(try CardFixture.card(height: 500))
        XCTAssertEqual(asked, 3)
    }
}

/// The card as the score's page gives it on an 11-inch iPad upright, with notes laid out on it.
enum CardFixture {
    static func answer(height: Double) -> [String: Any] {
        let options: [String: Any] = [
            "font": "Leland", "scale": 42, "pageWidth": 1890, "pageHeight": 60000, "adjustPageHeight": true, "pageMarginLeft": 40, "pageMarginRight": 40,
            "pageMarginTop": 50, "pageMarginBottom": 30, "spacingSystem": 12, "breaks": "auto", "minLastJustification": 0, "header": "none", "footer": "none",
            "justifyVertically": false, "svgViewBox": true, "expandNever": true,
        ]
        return ["options": options, "room": ["width": 794.0, "height": height, "widest": 1900.0]]
    }

    static func card(height: Double) throws -> CardLayout {
        try XCTUnwrap(CardLayout(answer(height: height)))
    }

    static func engraved(_ notation: Result<Engraver.Notation, EngraveError>, on card: CardLayout? = nil) throws -> Engraving {
        let card = try card ?? self.card(height: 890)
        return try notation.flatMap { LargeNotes.engrave($0, on: card, size: .auto, language: "en") }.get().engraving
    }
}
