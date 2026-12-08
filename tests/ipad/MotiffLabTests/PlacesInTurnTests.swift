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

    /// `place` heard playing, then stopped back at its start, as the workspace's reactions tell it.
    private func heardThrough(_ place: Range<Double>, _ inTurn: PlacesInTurn) {
        inTurn.followed(state: .playing, loop: place, tick: place.lowerBound + 240)
        inTurn.followed(state: .stopped, loop: place, tick: place.lowerBound)
    }

    func testStartLoopsTheFirstPlace() {
        let (inTurn, player, told) = run()
        inTurn.start([], on: player)
        XCTAssertNil(inTurn.current, "no places, no run")
        XCTAssertNil(player.loop)
        inTurn.start(places, on: player)
        XCTAssertEqual(player.loop, places[0], "the first place, in the piece's order")
        XCTAssertEqual(inTurn.current, 0)
        XCTAssertEqual(told.changed, [0])
        inTurn.followed(state: .stopped, loop: places[0], tick: places[0].lowerBound)
        XCTAssertEqual(inTurn.current, 0, "stopped before it played: the engine still starting it")
    }

    /// Each place heard through, the next one after the pause; after the last the run stops and the player gets the
    /// selection's loop back, as the run still holds it.
    func testNextMovesOnAfterThePauseAndTheRunStopsAfterTheLast() async {
        let (inTurn, player, told) = run()
        inTurn.start(places, on: player)
        heardThrough(places[0], inTurn)
        XCTAssertEqual(inTurn.current, 0, "the pause first")
        XCTAssertEqual(player.loop, places[0])
        await until { inTurn.current == 1 }
        let next = inTurn.current
        XCTAssertEqual(next, 1)
        XCTAssertEqual(player.loop, places[1], "the next place sounds")
        heardThrough(places[1], inTurn)
        XCTAssertNil(inTurn.current, "the last heard: the run is over")
        XCTAssertEqual(told.changed, [0, 1, nil])
        XCTAssertEqual(told.ended, 1, "the selection's loop given back")
    }

    /// E-harmony-9: in the pause, Play pressed or another loop ends the run, and no place starts after it.
    func testPlayOrAnotherLoopDuringThePauseEndsTheRun() async throws {
        let (inTurn, player, told) = run()
        inTurn.start(places, on: player)
        heardThrough(places[0], inTurn)
        inTurn.followed(state: .playing, loop: places[0], tick: places[0].lowerBound)
        XCTAssertNil(inTurn.current, "Play in the pause is the player's")
        XCTAssertEqual(told.ended, 1, "the run still held the loop: given back")

        inTurn.start(places, on: player)
        heardThrough(places[0], inTurn)
        player.setLoop(0..<960, play: false)
        inTurn.followed(state: .stopped, loop: player.loop, tick: 0)
        XCTAssertNil(inTurn.current, "another loop in the pause")
        try await Task.sleep(for: PlacesInTurn.pause + .milliseconds(300))
        let loop = player.loop
        XCTAssertEqual(loop, 0..<960, "no place starts after the pause")
        XCTAssertEqual(told.changed, [0, nil, 0, nil])
        XCTAssertEqual(told.ended, 1, "another owner took the loop: it is not taken from it")
    }

    /// `ended` only while the run still holds the loop: a pause in the middle and Stop give it back, another loop not.
    func testEndedGivesTheLoopBackOnlyWhileTheRunHoldsIt() {
        let (inTurn, player, told) = run()
        inTurn.start(places, on: player)
        inTurn.followed(state: .playing, loop: places[0], tick: 2400)
        inTurn.followed(state: .stopped, loop: places[0], tick: 3000)
        XCTAssertNil(inTurn.current, "paused in the middle")
        XCTAssertEqual(told.ended, 1)

        inTurn.start(places, on: player)
        inTurn.stop()
        XCTAssertEqual(told.ended, 2, "Stop")

        inTurn.start(places, on: player)
        player.setLoop(0..<960, play: false)
        inTurn.followed(state: .playing, loop: player.loop, tick: 0)
        XCTAssertNil(inTurn.current, "a selection's loop, the map or Expand took the player")
        inTurn.stop()
        XCTAssertEqual(told.ended, 2, "nothing given back over another owner's loop, nor by a stop with no run")
    }

    // MARK: - On the score's workspace, sounding

    /// A workspace on the kit's piece with its callbacks wired and its sound loaded; no page is drawn, as the touches here
    /// need none.
    private func loaded() async throws -> ScoreWorkspace {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        opened.append(piece.id)
        let workspace = ScoreWorkspace(piece: piece)
        players.append(workspace.player)
        workspace.wire()
        await workspace.player.load(piece: piece.id)
        let ready = workspace.player.ready
        let problem = workspace.player.problem ?? ""
        XCTAssertTrue(ready, "the sound loaded: \(problem)")
        return workspace
    }

    /// «Слушать подряд» pressed on the workspace, its first place heard playing.
    private func running(_ workspace: ScoreWorkspace) async {
        workspace.hearInTurn(places)
        let inside = places[0].lowerBound + 240
        await until { workspace.player.state == .playing && workspace.player.tick > inside }
        let state = workspace.player.state
        let shown = workspace.insights.inTurn
        XCTAssertEqual(state, .playing, "the first place sounds")
        XCTAssertEqual(shown, 0, "Insights shows it sounding")
    }

    /// What the workspace's reaction on the transport tells the run (`playerStateChanged`), with no view to run it here.
    private func followed(_ workspace: ScoreWorkspace) {
        let player = workspace.player
        workspace.inTurn.followed(state: player.state, loop: player.loop, tick: player.tick)
    }

    /// The engine plays the place once, stops back at its start, and the next one follows after the pause.
    func testAPlaceSoundsOnceAndTheNextFollows() async throws {
        let workspace = try await loaded()
        let short: [Range<Double>] = [720..<1440, 2160..<2880]
        workspace.hearInTurn(short)
        await until { workspace.player.state == .playing }
        followed(workspace)
        await until { workspace.player.state == .stopped }
        let stopped = workspace.player.state
        let at = workspace.player.tick
        XCTAssertEqual(stopped, .stopped, "once, not round and round")
        XCTAssertEqual(at, short[0].lowerBound, accuracy: 1, "back at its start")
        followed(workspace)
        await until { workspace.inTurn.current == 1 }
        let next = workspace.inTurn.current
        let loop = workspace.player.loop
        XCTAssertEqual(next, 1)
        XCTAssertEqual(loop, short[1])
        workspace.stopInTurn()
    }

    /// E-harmony-9 (the plan lead's decision 2): a tap on the paper, on a beat, or another selection stops the run and its
    /// sound; the tapped beat is where the playhead then stands.
    func testATouchOfTheNotesStopsTheRunAndItsSound() async throws {
        let workspace = try await loaded()
        await running(workspace)
        workspace.score.blankTapped?()
        await until { workspace.player.state == .stopped }
        try await Task.sleep(for: .milliseconds(300))
        let paper = workspace.player.state
        let run = workspace.inTurn.current
        let shown = workspace.insights.inTurn
        XCTAssertEqual(paper, .stopped, "a tap on the paper stops the sound, not only the run")
        XCTAssertNil(run)
        XCTAssertNil(shown, "the button says «Слушать подряд» again")

        await running(workspace)
        let beat: Range<Double> = 9600..<9840
        workspace.score.placeTapped?(beat)
        await until { workspace.player.state == .stopped }
        try await Task.sleep(for: .milliseconds(300))
        let tapped = workspace.player.state
        let tick = workspace.player.tick
        let ended = workspace.inTurn.current
        XCTAssertEqual(tapped, .stopped, "a tap on a beat stops it, rather than playing on from there")
        XCTAssertNil(ended)
        XCTAssertEqual(tick, beat.lowerBound, accuracy: 1, "the playhead stands on the beat tapped")

        await running(workspace)
        workspace.selectionChanged(ScoreSelection(onset: 0, end: 1920, firstBar: 1, lastBar: 1))
        await until { workspace.player.state == .stopped }
        try await Task.sleep(for: .milliseconds(300))
        let selected = workspace.player.state
        let gone = workspace.inTurn.current
        XCTAssertEqual(selected, .stopped, "another selection stops it")
        XCTAssertNil(gone)
    }

    /// #338 and T12 as they were: with no run, a tap on the paper stops nothing and a tap on a beat plays on from there.
    func testATouchWithNoRunLeavesThePlaybackAsItWas() async throws {
        let workspace = try await loaded()
        workspace.player.toggle()
        await until { workspace.player.state == .playing }
        workspace.score.blankTapped?()
        try await Task.sleep(for: .milliseconds(300))
        let paper = workspace.player.state
        XCTAssertEqual(paper, .playing, "a tap on the paper plays and stops nothing")
        workspace.score.placeTapped?(9600..<9840)
        await until { workspace.player.tick >= 9600 }
        let beat = workspace.player.state
        let tick = workspace.player.tick
        XCTAssertEqual(beat, .playing, "it plays on from the beat tapped")
        XCTAssertGreaterThanOrEqual(tick, 9600)
    }

    /// E-harmony-10: «Показать в нотах» on a place during the run ends it first, its sound too, and the playhead goes to
    /// the place's start.
    func testShowingAPlaceEndsTheRunFirst() async throws {
        let workspace = try await loaded()
        await running(workspace)
        workspace.insights.placeChosen?(9600)
        await until { workspace.player.state == .stopped }
        try await Task.sleep(for: .milliseconds(300))
        let state = workspace.player.state
        let run = workspace.inTurn.current
        let tick = workspace.player.tick
        XCTAssertEqual(state, .stopped, "the run's sound stops")
        XCTAssertNil(run)
        XCTAssertEqual(tick, 9600, accuracy: 1, "the playhead at the place shown")
    }
}
