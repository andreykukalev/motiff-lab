import UIKit
import XCTest

@testable import MotiffLab

/// The hand beside the stylus by its times alone (StylusHand), and a stroke whose touch the iPad took back; both on the notes: ScoreStylusTests.
@MainActor
final class StylusHandTests: XCTestCase {
    func testWhatTheHandDidJustBeforeTheStylusIsPutBackAndNothingOlder() {
        var now = 100.0
        var back: [String] = []
        let hand = StylusHand { now }
        hand.did { back.append("old") }
        now += 0.6
        hand.stylus(down: true)
        XCTAssertEqual(back, [], "more than half a second before: a finger's own act")
        XCTAssertTrue(hand.rests)
        hand.stylus(down: false)
        now += 0.4
        XCTAssertTrue(hand.rests, "half a second after it")
        now += 0.2
        XCTAssertFalse(hand.rests)
        hand.did { back.append("scrolled") }
        hand.stays()
        hand.stylus(down: true)
        XCTAssertEqual(back, [], "a scroll the finger lifted from stays")
        hand.stylus(down: false)
        now += 1
        XCTAssertFalse(hand.rests)
        hand.did { back.append("palm") }
        now += 0.3
        hand.stylus(down: true)
        hand.stylus(down: false)
        hand.stylus(down: true)
        XCTAssertEqual(back, ["palm"], "once")
    }

    func testALineWhoseTouchTheIPadTookBackStays() {
        let line = [InkSample(CGPoint(x: 10, y: 10)), InkSample(CGPoint(x: 60, y: 10))]
        XCTAssertTrue(InkInput.stays(line, byPencil: true))
        XCTAssertFalse(InkInput.stays(line, byPencil: false), "a second finger scrolls")
        XCTAssertFalse(InkInput.stays([line[0]], byPencil: true), "a dot nobody lifted")
    }
}
