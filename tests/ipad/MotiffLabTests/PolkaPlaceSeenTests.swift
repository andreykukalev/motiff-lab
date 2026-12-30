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
}
