import XCTest

@testable import MotiffLab

/// A PDF's map and its sheet (PolkaPdfMap, PolkaPdfSheetLead; canvas PS-09, PD-07): what of the pages shows in pages, and where the map's
/// frame leads them.
@MainActor
final class PolkaPdfLineTests: XCTestCase {
    private typealias Row = PolkaPdfSheetLead.Row

    /// Three pages one under the other, 1000 high and 20 apart.
    private let column = [Row(first: 1, pages: 1, top: 10, bottom: 1_010), Row(first: 2, pages: 1, top: 1_030, bottom: 2_030),
                          Row(first: 3, pages: 1, top: 2_050, bottom: 3_050)]

    func testAStretchOfAScrollIsInPages() throws {
        let stretch = try XCTUnwrap(PolkaPdfSheetLead.stretch(from: 520, to: 1_540, in: column))
        XCTAssertEqual(stretch.lowerBound, 0.5, accuracy: 0.001)
        XCTAssertEqual(stretch.upperBound, 1.5, accuracy: 0.001)
        XCTAssertEqual(PolkaPdfSheetLead.stretch(from: -40, to: 5_000, in: column), 0..<3, "past both ends")
        XCTAssertNil(PolkaPdfSheetLead.stretch(from: 0, to: 100, in: []))
    }

    /// What the frame shows and where it leads are one rule, there and back.
    func testTheSheetComesToWhereTheFrameIsLed() throws {
        for top in [10.0, 520, 1_030, 2_300] as [CGFloat] {
            let at = try XCTUnwrap(PolkaPdfSheetLead.stretch(from: top, to: top + 600, in: column)).lowerBound
            XCTAssertEqual(try XCTUnwrap(PolkaPdfSheetLead.top(of: at, in: column)), top, accuracy: 0.01)
        }
        let two = [Row(first: 1, pages: 2, top: 0, bottom: 800)]
        XCTAssertEqual(PolkaPdfSheetLead.stretch(from: 0, to: 800, in: two), 0..<2, "two side by side are one line")
    }

    /// Where the pages turn, the frame led to brings the view with its middle, two pages the pair nearest its start.
    func testTheFrameTurnsThePages() {
        func first(_ stretch: Range<Double>, _ size: PageViewSettings.Size) -> Int { PolkaPdfSheetLead.first(for: stretch, count: 48, size: size) }
        XCTAssertEqual(first(0..<1, .page), 1)
        XCTAssertEqual(first(0.4..<1.4, .page), 1)
        XCTAssertEqual(first(0.6..<1.6, .page), 2)
        XCTAssertEqual(first(47..<48, .page), 48)
        XCTAssertEqual(first(0.4..<2.4, .two), 1)
        XCTAssertEqual(first(0.6..<2.6, .two), 2)
        XCTAssertEqual(first(46..<48, .two), 47)
    }

    /// Up to a couple of dozen pages each has its number; of many the first, the last and the round ones, never one on another (E-pdf-13).
    func testTheNumbersOfManyPagesKeepApart() {
        XCTAssertEqual(PolkaMapPicture.numbered(count: 5, step: 230), Set(1...5))
        XCTAssertEqual(PolkaMapPicture.numbered(count: 0, step: 230), [])
        XCTAssertEqual(PolkaMapPicture.numbered(count: 100, step: 11.5), [1, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100])
        for (count, width) in [(48, 700), (100, 1_152), (100, 702), (400, 792)] as [(Int, CGFloat)] {
            let step = width / CGFloat(count)
            let places = PolkaMapPicture.numbered(count: count, step: step).sorted()
            XCTAssertEqual([places.first, places.last], [1, count])
            for (one, next) in zip(places, places.dropFirst()) { XCTAssertGreaterThanOrEqual(CGFloat(next - one) * step, 39, "\(count) pages") }
        }
    }

    func testTheMapHasABracketForEachPage() {
        let what = PolkaPdfMap.what(count: 3, pale: false)
        XCTAssertEqual(what.sections.map(\.number), [1, 2, 3])
        XCTAssertEqual(what.sections.map(\.span), [0..<1, 1..<2, 2..<3])
        XCTAssertFalse(what.hand)
        XCTAssertEqual(PolkaPdfMap.what(count: 0, pale: true).sections, [])
    }

    /// A page chosen among all of them: what shows then, two pages in view or one.
    func testThePagesAChosenPageIsShownWith() {
        XCTAssertEqual(PolkaPdfSession.landing(on: 30, shown: 1...2, count: 48), 30...31)
        XCTAssertEqual(PolkaPdfSession.landing(on: 48, shown: 1...2, count: 48), 47...48, "the last page with the one before it")
        XCTAssertEqual(PolkaPdfSession.landing(on: 18, shown: 17...18, count: 48), 17...18, "in view already")
        XCTAssertEqual(PolkaPdfSession.landing(on: 48, shown: 3...3, count: 48), 48...48)
    }
}
