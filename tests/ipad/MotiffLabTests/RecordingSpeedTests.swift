import XCTest

@testable import MotiffLab

/// A recording's speed, in percent of its own (`RecordingSpeed`), a slider's grid, the steps of − and +, and how a held − or + steps
/// (`PolkaHold`).
@MainActor
final class RecordingSpeedTests: XCTestCase {
    /// Kit rules, «Скорость» of a recording (test 55): five speeds, the recording's own among them, each written as the button shows it.
    func testARecordingHasFiveSpeeds() {
        XCTAssertEqual(RecordingSpeed.choices.map { TempoShare.text(TempoShare.share($0)) }, ["0.25", "0.5", "0.75", "1.0", "1.25"])
        XCTAssertTrue(RecordingSpeed.choices.contains(RecordingSpeed.own))
        XCTAssertTrue(RecordingSpeed.choices.allSatisfy(RecordingSpeed.range.contains))
    }

    /// A slider of 25 to 150 by 5 sets the value of its grid nearest the finger, held within its range; with no step it takes every
    /// whole value.
    func testTheSliderSetsTheValueOfItsGridUnderTheFingerWithinItsRange() {
        let range = RecordingSpeed.range
        let step = 5
        XCTAssertEqual(PolkaSlider.value(at: 0, in: range, step: step), 25)
        XCTAssertEqual(PolkaSlider.value(at: 1, in: range, step: step), 150)
        XCTAssertEqual(PolkaSlider.value(at: 0.36, in: range, step: step), 70)
        XCTAssertEqual(PolkaSlider.value(at: 0.01, in: range, step: step), 25, "no step of 1 %")
        XCTAssertEqual(PolkaSlider.value(at: 0.03, in: range, step: step), 30)
        XCTAssertEqual(PolkaSlider.value(at: -3, in: range, step: step), 25)
        XCTAssertEqual(PolkaSlider.value(at: 7, in: range, step: step), 150)
        XCTAssertEqual(PolkaSlider.value(at: 0.01, in: range), 26)
        XCTAssertEqual(PolkaSlider.part(of: 70, in: range), 0.36, accuracy: 0.0001)
        XCTAssertEqual(PolkaSlider.part(of: 400, in: range), 1)
    }

    /// A recording's speed starts where music-core allows (`Limits.speeds`), which may be no multiple of 5: the grid stays
    /// on the multiples of 5 (anchored at 0), the range's ends stops too, so no step or slide lands on 68 % (E-speed-1).
    func testTheSpeedsGridStaysOnFivesFromALowerLimitOffIt() {
        let range = 63...150
        let step = 5
        XCTAssertEqual(range.stepped(from: 63, by: step, up: true), 65)
        XCTAssertEqual(range.stepped(from: 65, by: step, up: true), 70)
        XCTAssertEqual(range.stepped(from: 65, by: step, up: false), 63, "down to the limit itself")
        XCTAssertEqual(range.stepped(from: 63, by: step, up: false), 63)
        XCTAssertEqual(PolkaSlider.value(at: 0, in: range, step: step), 63)
        XCTAssertEqual(PolkaSlider.value(at: 0.04, in: range, step: step), 65, "66.48 is nearer 65 than 70")
        XCTAssertEqual(PolkaSlider.value(at: 0.5, in: range, step: step), 105, "106.5 is nearer 105")
        XCTAssertEqual(PolkaSlider.value(at: 1, in: range, step: step), 150)
        let ticks = PolkaSlider.ticks(in: range, step: step, marks: 25)
        XCTAssertEqual(ticks.first?.value, 65)
        XCTAssertTrue(ticks.allSatisfy { $0.value % step == 0 })
        XCTAssertEqual(ticks.filter(\.long).map(\.value), [75, 100, 125, 150])
    }

    /// Kit rules, «Скорость (и у нот, и у записи)»: − and + go by 5 %, to the next value of 5 in their direction, and stop
    /// at 25 and 150; a value between (a tempo typed, the ramp's step, an older file) stays until a step moves it.
    func testAStepOfTheSpeedGoesToTheNextFivePercentInItsDirectionWithinTheRange() {
        let range = RecordingSpeed.range
        let step = 5
        XCTAssertEqual(range.stepped(from: 70, by: step, up: false), 65)
        XCTAssertEqual(range.stepped(from: 70, by: step, up: true), 75)
        XCTAssertEqual(range.stepped(from: 69, by: step, up: false), 65)
        XCTAssertEqual(range.stepped(from: 69, by: step, up: true), 70)
        XCTAssertEqual(range.stepped(from: 26, by: step, up: false), 25)
        XCTAssertEqual(range.stepped(from: 25, by: step, up: false), 25, "off at the slowest")
        XCTAssertEqual(range.stepped(from: 148, by: step, up: true), 150)
        XCTAssertEqual(range.stepped(from: 150, by: step, up: true), 150, "off at the fastest")
        XCTAssertEqual(range.stepped(from: 77, by: 1, up: true), 78, "a step of 1 for the steppers that have it")
    }

    /// The − or + held steps faster the longer it is held (kit rules, «Скорость»: «удержание шагает быстрее»; Andrei's
    /// answer 1 of 18.12, `behavior.repeat-…`): the first repeat after 400 ms, then every 150 ms, and past 1.5 s every
    /// 80 ms, not 60, so a finger can still let go on the value it wants.
    func testAHeldStepRepeatsAfterItsDelayAndFasterOnceHeldLong() {
        var times: [TimeInterval] = []
        var last: TimeInterval?
        while times.count < 40 {
            let next = PolkaHold.next(after: last)
            times.append(next)
            last = next
        }
        XCTAssertEqual(PolkaBehavior.repeatDelay, 0.4, accuracy: 0.0001)
        XCTAssertEqual(PolkaBehavior.repeatInterval, 0.15, accuracy: 0.0001)
        XCTAssertEqual(PolkaBehavior.repeatFastAfter, 1.5, accuracy: 0.0001)
        XCTAssertEqual(PolkaBehavior.repeatIntervalFast, 0.08, accuracy: 0.0001, "80 ms, Andrei's answer 1")
        XCTAssertEqual(times[0], PolkaBehavior.repeatDelay, accuracy: 0.0001)
        XCTAssertEqual(times[1] - times[0], PolkaBehavior.repeatInterval, accuracy: 0.0001)
        let gaps = zip(times.dropFirst(), times).map { $0 - $1 }
        let fast = times.firstIndex { $0 >= PolkaBehavior.repeatFastAfter }
        XCTAssertNotNil(fast)
        if let fast {
            XCTAssertTrue(gaps[..<fast].allSatisfy { abs($0 - PolkaBehavior.repeatInterval) < 0.0001 })
            XCTAssertTrue(gaps[fast...].allSatisfy { abs($0 - PolkaBehavior.repeatIntervalFast) < 0.0001 })
        }
    }

    /// E-speed-2: a tap steps once as it is lifted; a hold that has stepped takes no step more as it is let go.
    func testAHoldThatHasSteppedTakesNoStepMoreOnItsLift() {
        var press = PolkaHold.Press()
        press.begin()
        press.end()
        XCTAssertTrue(press.lifted(), "a tap steps once")

        press.begin()
        XCTAssertTrue(press.due())
        XCTAssertTrue(press.due())
        press.end()
        XCTAssertFalse(press.lifted(), "the lift of a hold is no step more")

        press.begin()
        press.end()
        XCTAssertTrue(press.lifted(), "the next tap steps again")
    }

    /// E-speed-2: a slide off ends the hold: no step of the schedule comes after it, and the next tap still steps.
    func testASlideOffEndsTheHoldAndLeavesTheNextTapItsStep() {
        var press = PolkaHold.Press()
        press.begin()
        XCTAssertTrue(press.due())
        press.end()
        XCTAssertFalse(press.holding)
        XCTAssertFalse(press.due(), "no step after the finger slid off")

        press.begin()
        press.end()
        XCTAssertTrue(press.lifted(), "a slide off's step does not eat the next tap")
    }

    /// A slider draws its ticks (`size.slider`): one every 5 from 25 to 150, the long ones with their
    /// numbers at 25, 50, … 150.
    func testTheSlidersTicksStandEveryStepAndTheLongOnesEveryTwentyFive() {
        let ticks = PolkaSlider.ticks(in: RecordingSpeed.range, step: 5, marks: 25)
        XCTAssertEqual(ticks.count, 26)
        XCTAssertEqual(ticks.first?.value, 25)
        XCTAssertEqual(ticks.last?.value, 150)
        XCTAssertEqual(ticks.filter(\.long).map(\.value), [25, 50, 75, 100, 125, 150])
        XCTAssertGreaterThanOrEqual(PolkaSize.sliderHeight, PolkaSize.touchMin, "the thumb's touch is the row's, 44 at least")
    }
}
