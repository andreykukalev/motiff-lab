import XCTest

@testable import MotiffLab

/// «Слушать подряд» (v1.17, `PlacesInTurn.step`): what a change of the transport or the loop means for the place sounding.
final class PlacesInTurnTests: XCTestCase {
    private let place: Range<Double> = 1920..<5760

    private func step(started: Bool, _ state: TransportState, loop: Range<Double>?, tick: Double) -> PlacesInTurn.Step {
        PlacesInTurn.step(place: place, started: started, state: state, loop: loop, tick: tick)
    }

    func testAPlaceStartingOrPlayingIsWaitedFor() {
        XCTAssertEqual(step(started: false, .stopped, loop: place, tick: 1920), .wait, "the engine still starting it")
        XCTAssertEqual(step(started: true, .playing, loop: place, tick: 3000), .wait)
    }

    func testAPlacePlayedOnceAndBackAtItsStartIsHeardThrough() {
        XCTAssertEqual(step(started: true, .stopped, loop: place, tick: 1920), .next)
    }

    /// E-harmony-9: a pause, or another loop (a selection, the map, Expand), is the player's: the run ends.
    func testAPauseOrAnotherLoopEndsTheRun() {
        XCTAssertEqual(step(started: true, .stopped, loop: place, tick: 3000), .end, "paused in the middle")
        XCTAssertEqual(step(started: true, .playing, loop: 0..<960, tick: 100), .end, "another loop")
        XCTAssertEqual(step(started: false, .stopped, loop: nil, tick: 0), .end, "no loop")
    }
}
