import XCTest

@testable import MotiffLab

/// The chosen place the eye holds on to as one view of the piece gives way to another (PolkaPlaceSeen; behavior.ru.md, part 10, «Опора»).
final class PolkaPlaceSeenTests: XCTestCase {
    private let room = CGRect(x: 0, y: 0, width: 400, height: 300)

    /// Eight bars of 100 ticks, four to a line, each 100 by 50, the lines `apart`.
    private func bars(top: CGFloat = 0, apart: CGFloat = 100, scale: CGFloat = 1) -> [PolkaPieceBarFrame] {
        (0..<8).map { index in
            let frame = CGRect(x: CGFloat(index % 4) * 100 * scale, y: top + CGFloat(index / 4) * apart, width: 100 * scale, height: 50 * scale)
            return PolkaPieceBarFrame(tick: Double(index) * 100, line: index / 4, frame: frame)
        }
    }

    func testThePlaceIsTheBarsItTouchesOnItsFirstLineInView() {
        XCTAssertEqual(PolkaPlaceSeen.first(of: 150..<250, among: bars(), in: room),
                       PolkaPlaceSeen(bars: [100, 200], frame: CGRect(x: 100, y: 0, width: 200, height: 50)), "a place inside bars is seen by those bars")
        XCTAssertEqual(PolkaPlaceSeen.first(of: 200..<600, among: bars(), in: room)?.bars, [200, 300], "the first of its lines")
        XCTAssertEqual(PolkaPlaceSeen.first(of: 200..<600, among: bars(top: -60), in: room)?.bars, [400, 500], "that one is out of view")
        XCTAssertNil(PolkaPlaceSeen.first(of: 0..<100, among: bars(top: 400), in: room))
        XCTAssertNil(PolkaPlaceSeen.first(of: 0..<100, among: [], in: room))
    }

    func testTheSameBarsAreFoundInAnotherView() throws {
        let seen = try XCTUnwrap(PolkaPlaceSeen.first(of: 500..<700, among: bars(), in: room))
        XCTAssertEqual(seen.frame(among: bars(top: 20, apart: 30, scale: 0.5), in: room), CGRect(x: 50, y: 50, width: 100, height: 25))
        XCTAssertNil(seen.frame(among: bars(top: 260), in: room), "not in view there: it goes nowhere")
        XCTAssertNil(seen.frame(among: Array(bars().prefix(6)), in: room), "a bar is missing")
    }

    func testAPlaceInOneLongLineGoesBackWithTheBarsTheNotesHaveOnOneLine() throws {
        let row = (0..<8).map { PolkaPieceBarFrame(tick: Double($0) * 100, line: 0, frame: CGRect(x: CGFloat($0) * 40, y: 0, width: 40, height: 50)) }
        let seen = try XCTUnwrap(PolkaPlaceSeen.first(of: 200..<800, among: row, in: room))
        let cut = try XCTUnwrap(seen.onOneLine(of: bars(), among: row))
        XCTAssertEqual(cut, PolkaPlaceSeen(bars: [200, 300], frame: CGRect(x: 80, y: 0, width: 80, height: 50)))
        XCTAssertEqual(cut.frame(among: bars(), in: room), CGRect(x: 200, y: 0, width: 200, height: 50))
        XCTAssertNil(seen.onOneLine(of: Array(bars().suffix(2)), among: row), "the notes do not have its first bar")
    }

    /// A draft counts from its own beginning, its page from the web view's corner.
    func testABarOfADraftIsSeenAtItsPlaceInThePieceAndTheWindow() throws {
        let corner = CGPoint(x: 10, y: 64)
        let row = bars().prefix(2).map { $0.seen(at: corner, from: 400) }
        XCTAssertEqual(row.map(\.tick), [400, 500])
        XCTAssertEqual(row[1].frame, CGRect(x: 110, y: 64, width: 100, height: 50))
        XCTAssertEqual(bars()[1].seen(scale: 2, at: corner).frame, CGRect(x: 210, y: 64, width: 200, height: 100))
        let place = try XCTUnwrap(PolkaPlaceSeen.first(of: 400..<600, among: bars(), in: room))
        XCTAssertEqual(place.frame(among: row, in: room), CGRect(x: 10, y: 64, width: 200, height: 50))
        let inside = bars().prefix(2).map { $0.seen(at: corner, from: 450) }
        XCTAssertNil(place.frame(among: inside, in: room), "a draft that begins inside a bar")
    }
}
