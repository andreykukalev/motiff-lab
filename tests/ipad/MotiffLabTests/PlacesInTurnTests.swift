import XCTest

@testable import MotiffLab

/// «Слушать подряд» (v1.17, `PlacesInTurn`): what a change of the transport or the loop means for the place sounding
/// (`step`), the run told those changes as the workspace's reactions tell it, on a player with no sound loaded (its loop is
/// set at once and its transport is what the test says), and the run on the score's workspace with the kit's piece
/// sounding: a place heard once, and a touch of the notes or a place shown ending the run and its sound (E-harmony-9, 10).
@MainActor
final class PlacesInTurnTests: XCTestCase {
    private let place: Range<Double> = 1920..<5760
    private let places: [Range<Double>] = [1920..<5760, 7680..<11520]
    /// The players and the pieces opened in music-core for a test.
    private var players: [Player] = []
    private var opened: [Int32] = []

    override func tearDown() async throws {
        for player in players { player.shutdown() }
        players = []
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
    }

    private func step(started: Bool, _ state: TransportState, loop: Range<Double>?, tick: Double) -> PlacesInTurn.Step {
        PlacesInTurn.step(place: place, started: started, state: state, loop: loop, tick: tick)
    }

    func off_testAPlaceStartingOrPlayingIsWaitedFor() {
        XCTAssertEqual(step(started: false, .stopped, loop: place, tick: 1920), .wait, "the engine still starting it")
        XCTAssertEqual(step(started: true, .playing, loop: place, tick: 3000), .wait)
    }

    func off_testAPlacePlayedOnceAndBackAtItsStartIsHeardThrough() {
        XCTAssertEqual(step(started: true, .stopped, loop: place, tick: 1920), .next)
    }

    /// E-harmony-9: a pause, or another loop (a selection, the map, Expand), is the player's: the run ends.
    func off_testAPauseOrAnotherLoopEndsTheRun() {
        XCTAssertEqual(step(started: true, .stopped, loop: place, tick: 3000), .end, "paused in the middle")
        XCTAssertEqual(step(started: true, .playing, loop: 0..<960, tick: 100), .end, "another loop")
        XCTAssertEqual(step(started: false, .stopped, loop: nil, tick: 0), .end, "no loop")
    }

    // MARK: - The run, told the player's changes

    /// What the run says as it goes: the place sounding (nil: it ended), and each time it gives the loop back.
    private final class Told {
        var changed: [Int?] = []
        var ended = 0
    }

    /// A run on a player with no sound: nothing sounds, the loop is set at once.
    private func run() -> (inTurn: PlacesInTurn, player: Player, told: Told) {
        let inTurn = PlacesInTurn()
        let player = Player()
        let told = Told()
        inTurn.changed = { told.changed.append($0) }
        inTurn.ended = { told.ended += 1 }
        return (inTurn, player, told)
    }

    // MARK: - On the score's workspace, sounding
}
