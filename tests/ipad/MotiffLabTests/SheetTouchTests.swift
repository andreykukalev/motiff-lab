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

    /// Clean paper, where a panel was, hears the stylus as it hears a finger: it brings back the panels it put away (E-paper-20).
    func testTheStylusTouchesCleanPaper() {
        XCTAssertTrue(SheetTouch().takes(.direct))
        XCTAssertTrue(SheetTouch().takes(.pencil))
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
        XCTAssertEqual(way([300, 306], rests: 0.6).time, 0.61, accuracy: 0.001, "how long it was down, which the paper asks")
    }

    /// A flick too short for UIKit's swipe turns the page its way, along the row only, and only where a swipe turns.
    func testAShortFlickTurnsThePages() {
        let gestures = PageTurnGestures()
        var turns: [Int] = []
        gestures.turned = { turns.append($0) }
        gestures.flicked(CGVector(dx: -400, dy: 10))
        XCTAssertEqual(turns, [], "where no swipe turns")
        gestures.swipes = { true }
        for speed in [CGVector(dx: -400, dy: 10), CGVector(dx: 400, dy: 10), CGVector(dx: 100, dy: 400)] {
            _ = gestures.gestureRecognizer(UISwipeGestureRecognizer(), shouldReceive: UITouch())
            gestures.flicked(speed)
        }
        XCTAssertEqual(turns, [1, -1])
        gestures.flicked(CGVector(dx: -400, dy: 10))
        gestures.flicked(CGVector(dx: -400, dy: 10))
        XCTAssertEqual(turns, [1, -1, 1], "one finger's way turns once, told as a swipe and as a flick")
    }

    /// Only the sheet the finger led comes back; one the music moved under a resting finger stays (E-touch-1).
    func testOnlyTheSheetTheFingerLedComesBack() {
        for (state, led) in [(UIGestureRecognizer.State.possible, false), (.failed, false), (.began, true), (.changed, true), (.ended, true)] {
            let scroll = Led(state)
            scroll.contentOffset.y = 40
            var sheet = LedSheet(scroll)
            scroll.contentOffset.y = 55
            sheet.follow()
            XCTAssertEqual(sheet.led, led, "\(state.rawValue)")
            sheet.comesBack()
            XCTAssertEqual(scroll.contentOffset.y, 40)
        }
    }

    /// A scroll view whose own gesture stands in a state of its own.
    private final class Led: UIScrollView {
        private let pan: ToldPan
        override var panGestureRecognizer: UIPanGestureRecognizer { pan }

        init(_ state: UIGestureRecognizer.State) {
            pan = ToldPan(state)
            super.init(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
            contentSize = CGSize(width: 100, height: 1000)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("made in code") }
    }
}
