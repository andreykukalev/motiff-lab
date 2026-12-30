import XCTest

@testable import MotiffLab

/// The dots of the beats at the top (kit rules, «Точки долей»): each lights when its click is heard and stays until the next.
@MainActor
final class MetronomeDotsTests: XCTestCase {
    private func beat(_ index: Int, sounds: Bool = true) -> ClickBeat { ClickBeat(index: index, of: 3, sounds: sounds) }

    func testADotLightsWhenItsClickIsHeardAndStaysUntilTheNext() {
        let dots = MetronomeDots()
        dots.take(beat(0), at: 1)
        dots.step(at: 2)
        XCTAssertNil(dots.shown, "the metronome is off")
        dots.follow(.notes, beats: 4)
        XCTAssertEqual(dots.shown, .init(beats: 4, now: nil, silent: false), "the bar's beats before any is heard")
        dots.take(beat(0), at: 10.2)
        dots.take(beat(1), at: 10.7)
        dots.step(at: 10.1)
        XCTAssertNil(dots.shown?.now, "on its way to the headphones")
        dots.step(at: 10.2)
        XCTAssertEqual(dots.shown, .init(beats: 3, now: 0, silent: false))
        dots.step(at: 10.6)
        XCTAssertEqual(dots.shown?.now, 0)
        dots.step(at: 10.7)
        XCTAssertEqual(dots.shown?.now, 1)
        dots.follow(.nothing, beats: 3)
        XCTAssertNil(dots.shown)
    }

    func testABarThatDoesNotClickHasHollowDotsThatStand() {
        let dots = MetronomeDots()
        dots.follow(.notes, beats: 3)
        dots.take(beat(0, sounds: false), at: 1)
        dots.step(at: 1)
        let hollow = dots.shown
        XCTAssertEqual(hollow, .init(beats: 3, now: nil, silent: true))
        dots.take(beat(1, sounds: false), at: 2)
        dots.step(at: 2)
        XCTAssertEqual(dots.shown, hollow)
        dots.follow(.nothing, beats: 3)
    }

    func testTheMetronomeAloneIsAskedWhatIsHeardAndTheNotesBeatsAreNotItsOwn() {
        let dots = MetronomeDots()
        var heard: ClickBeat?
        dots.follow(.clock { heard }, beats: 3)
        dots.take(beat(2), at: 0)
        dots.step(at: 1)
        XCTAssertNil(dots.shown?.now)
        heard = beat(1)
        dots.step(at: 1)
        XCTAssertEqual(dots.shown?.now, 1)
        dots.follow(.nothing, beats: 3)
    }

    /// A cell of 38 for every beat, closer where there is less room, and the beat heard alone in a very narrow one.
    func testTheDotsGiveWayToTheRoom() {
        let dots = PolkaBeatDots(shown: .init(beats: 4, now: 2, silent: false))
        for (room, width) in [(200, 4 * PolkaSize.beatCell), (120, 4 * PolkaSize.beatNowFirst), (60, PolkaSize.beatCell)] as [(CGFloat, CGFloat)] {
            XCTAssertEqual(OfferedSize.of(dots, width: room).width, width, accuracy: 0.5, "in \(room)")
        }
    }
}
