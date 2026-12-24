import XCTest

@testable import MotiffLab

/// The way out of sight-reading by a slide (kit rules, «Игра с листа: выход сдвигом», 17.12; canvas D-01…D-03): only a
/// release past the kit's threshold of the way leaves; a tap or a short drag springs back (E-sight-1).
final class PolkaExitSliderTests: XCTestCase {
    func off_testOnlyAReleasePastTheThresholdLeaves() {
        XCTAssertFalse(PolkaExitSlider.leaves(0), "a tap does not leave")
        XCTAssertFalse(PolkaExitSlider.leaves(0.5), "a short drag springs back")
        XCTAssertFalse(PolkaExitSlider.leaves(PolkaBehavior.exitSliderThreshold - 0.01))
        XCTAssertTrue(PolkaExitSlider.leaves(PolkaBehavior.exitSliderThreshold))
        XCTAssertTrue(PolkaExitSlider.leaves(1))
    }

    /// The handle travels the track less itself and its insets; a drag back or past the end holds it at the ends.
    func off_testTheHandleSlidesWithTheFingerBetweenTheEnds() {
        let travel = PolkaExitSlider.travel
        XCTAssertEqual(travel, PolkaSize.exitSlider.width - PolkaSize.exitSlider.height, accuracy: 0.001,
                       "the handle's insets are what the track's height leaves around it")
        XCTAssertEqual(PolkaExitSlider.slid(across: 0), 0)
        XCTAssertEqual(PolkaExitSlider.slid(across: -40), 0)
        XCTAssertEqual(PolkaExitSlider.slid(across: travel / 2), 0.5, accuracy: 0.001)
        XCTAssertEqual(PolkaExitSlider.slid(across: travel * 2), 1)
        XCTAssertFalse(PolkaExitSlider.leaves(PolkaExitSlider.slid(across: travel * 0.8)))
        XCTAssertTrue(PolkaExitSlider.leaves(PolkaExitSlider.slid(across: travel * 0.9)))
    }

    /// The end of the track shows where to slide, an arrow, never a «×» that asks for a tap which does not leave (Andrei's
    /// answer 4 of 18.12).
    func off_testTheEndShowsAnArrowNotACross() {
        XCTAssertEqual(PolkaExitSlider.endSign, .right)
    }
}
