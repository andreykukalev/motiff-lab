import XCTest

@testable import MotiffLab

/// A finger's touch of the notes, a PDF or clean paper that slipped a little is a touch still, and a flick turns from any
/// distance (kit rules, «Зоны касания и жесты»; IN-01, E-touch-1).
@MainActor
final class SheetTouchTests: XCTestCase {
    /// The finger's way by its places, ten milliseconds from one to the next.
    private func way(_ places: [CGFloat], rests: TimeInterval = 0) -> FingerWay {
        var way = FingerWay(from: CGPoint(x: 400, y: places[0]), at: 5)
        for (index, y) in places.enumerated().dropFirst() { way.goes(to: CGPoint(x: 400, y: y), at: 5 + Double(index) / 100) }
        if rests > 0, let last = places.last { way.goes(to: CGPoint(x: 400, y: last), at: 5 + Double(places.count - 1) / 100 + rests) }
        return way
    }

    private func isTouch(_ way: FingerWay) -> Bool {
        SheetTouch.isTouch(slip: way.slip, speed: hypot(way.speed.dx, way.speed.dy))
    }

    /// Under ten points iPadOS does not scroll, and whatever the speed it is a touch; from there to 24 the speed at the lift
    /// says; past that it is none.
    func testASlipIsATouchUnlessItFlicksOrGoesPastTheLimit() {
        XCTAssertTrue(SheetTouch.isTouch(slip: 9, speed: 900))
        XCTAssertTrue(SheetTouch.isTouch(slip: 23, speed: PolkaTouchMeasure.flick - 1))
        XCTAssertFalse(SheetTouch.isTouch(slip: 10, speed: PolkaTouchMeasure.flick), "a flick")
        XCTAssertFalse(SheetTouch.isTouch(slip: PolkaBehavior.touchSlop, speed: 0), "led away")
    }

    /// The farthest the finger was counts, not where it lifted; and the speed is that of its last moments.
    func testAFingerIsJudgedByItsFarthestAndByHowItLifts() {
        XCTAssertFalse(isTouch(way([300, 315, 330, 315, 300], rests: 0.2)), "led away and back")
        XCTAssertFalse(isTouch(way([300, 306, 312, 318])), "18 points at 600 a second")
        XCTAssertTrue(isTouch(way([300, 306, 312, 318], rests: 0.2)), "the same, then at rest")
        XCTAssertEqual(way([300, 306, 312, 318]).speed.dy, 600, accuracy: 1)
        XCTAssertEqual(way([300]).speed, .zero)
    }

    /// A flick too short for UIKit's swipe turns the page its way, along the row only, and only where a swipe turns.
    func testAShortFlickTurnsThePages() {
        let gestures = PageTurnGestures()
        var turns: [Int] = []
        gestures.turned = { turns.append($0) }
        gestures.flicked(CGVector(dx: -400, dy: 10))
        XCTAssertEqual(turns, [], "where no swipe turns")
        gestures.swipes = { true }
        gestures.flicked(CGVector(dx: -400, dy: 10))
        gestures.flicked(CGVector(dx: 400, dy: 10))
        gestures.flicked(CGVector(dx: 100, dy: 400))
        XCTAssertEqual(turns, [1, -1])
    }
}
