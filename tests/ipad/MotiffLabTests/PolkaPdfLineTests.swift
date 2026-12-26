import XCTest
@testable import MotiffLab

/// The line of a PDF's pages over the shelf (canvas PS-09, PD-07): where the pages and their numbers stand on it, and the
/// page a finger on it opens.
@MainActor
final class PolkaPdfLineTests: XCTestCase {
    /// Canvas PS-09 to the point: five pages across 1194, each with its number.
    func testTheStripHasALineForEachPage() {
        let map = PolkaPagesLineMap(count: 5, shown: 1...2, width: 1_194)
        XCTAssertEqual(map.line(1).lowerBound, 26, accuracy: 0.1)
        XCTAssertEqual(map.line(1).upperBound, 246.4, accuracy: 0.1)
        XCTAssertEqual(map.line(5).lowerBound, 947.6, accuracy: 0.1)
        XCTAssertEqual(map.line(5).upperBound, 1_168, accuracy: 0.1)
        for count in [5, 48] {
            let marks = PolkaPagesLineMap(count: count, shown: nil, width: 1_194).marks
            XCTAssertTrue(marks.contains { $0.words == "1" } && marks.allSatisfy { !$0.inView }, "PD-03: no page is in view")
        }
        XCTAssertEqual(map.marks.map(\.words), ["1", "2", "3", "4", "5"])
        XCTAssertEqual(map.marks.map(\.inView), [true, true, false, false, false])
        XCTAssertEqual(map.marks[2].x, 597, accuracy: 0.1)
    }

    /// E-pdf-13: the numbers of many pages never stand on each other, and the pages in view have theirs.
    func testTheNumbersOfManyPagesKeepApart() {
        for (count, width) in [(30, 1_194), (100, 1_194), (100, 744), (400, 834)] as [(Int, CGFloat)] {
            for page in [1, count / 2, count - 1] {
                let map = PolkaPagesLineMap(count: count, shown: page...(page + 1), width: width)
                XCTAssertEqual(map.marks.filter(\.inView).map(\.words), ["\(page)–\(page + 1)"])
                let places = map.marks.map(\.x).sorted()
                XCTAssertGreaterThan(places.count, 3, "\(count) pages")
                for (one, next) in zip(places, places.dropFirst()) { XCTAssertGreaterThan(next - one, 40, "\(count) pages, \(page)") }
                XCTAssertLessThanOrEqual(map.line(count).upperBound, width - 24 + 0.1)
            }
        }
    }

    /// Canvas PD-07 to the point: 48 pages across 1194 on one line, numbers at the ends, the round pages and those in view.
    func testALongPdfHasOneLineWithItsRoundPages() {
        XCTAssertFalse(PolkaPagesLineMap(count: 12, shown: 1...2, width: 1_194).ruled, "up to twelve pages each has its number")
        let map = PolkaPagesLineMap(count: 48, shown: 17...18, width: 1_194)
        XCTAssertTrue(map.ruled)
        XCTAssertEqual(map.line(10).lowerBound, 238.9, accuracy: 0.1)
        XCTAssertEqual(map.line(48).upperBound, 1_170, accuracy: 0.1)
        XCTAssertEqual(map.round, [1, 10, 20, 30, 40, 48])
        XCTAssertEqual(map.marks.sorted { $0.x < $1.x }.map(\.words), ["1", "10", "17–18", "20", "30", "40", "48"])
        XCTAssertEqual(map.middle(17...18), 429.9, accuracy: 0.1)
    }

    /// A finger on the line: the page under it, and what it opens, two pages in view or one.
    func testAFingerOnTheLineOpensThePageUnderIt() {
        let map = PolkaPagesLineMap(count: 48, shown: 1...2, width: 1_194)
        for page in [1, 2, 30, 48] { XCTAssertEqual(map.page(at: map.middle(page...page)), page) }
        XCTAssertEqual([map.page(at: -5), map.page(at: 1_194)], [1, 48], "past the ends")
        XCTAssertEqual(PolkaPdfSession.landing(on: 30, shown: 1...2, count: 48), 30...31)
        XCTAssertEqual(PolkaPdfSession.landing(on: 48, shown: 1...2, count: 48), 47...48, "the last page with the one before it")
        XCTAssertEqual(PolkaPdfSession.landing(on: 18, shown: 17...18, count: 48), 17...18, "in view already")
        XCTAssertEqual(PolkaPdfSession.landing(on: 48, shown: 3...3, count: 48), 48...48)
        XCTAssertEqual(PolkaLeafBubble.start(over: 430, width: 1_194), 370, accuracy: 0.1)
        XCTAssertEqual(PolkaLeafBubble.start(over: 30, width: 1_194), 8, accuracy: 0.1, "whole on the screen at an end")
    }
}
