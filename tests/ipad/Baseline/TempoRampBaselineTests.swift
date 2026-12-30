import XCTest

@testable import MotiffLab

/// PLAY-09 (docs/ux-baseline.md; the plan of 1.13 «Следом», item 3, Andrei's go of 2026-12-07 10:08 UTC; built in 1.13 by
/// tempo-ramp, #953; in shares of the piece's tempo, not percents, since 1.30, his assignment of 29.12): «Ускорять по
/// кругу» in the tempo's window over the chosen place, off until turned on, from 0.7× to 1.0× by 0.05× every 2 times round
/// on a fresh iPad; on, Цикл goes on and the pace to the start; the pace steps on the loop's times round and holds at the
/// target; a pause keeps it; the hand on the pace, Цикл off or another selection ends it, the pace staying where it came
/// to; the numbers kept on this iPad, the ramp never. Taken through the screen's player and its one pace (`TempoSetting`),
/// the engine's count of times round told as its position reports carry it, in Russian; the window drawn, the sound and
/// VoiceOver's voice are the device's.
@MainActor
final class TempoRampBaselineTests: XCTestCase {
    private let russian = UIText(language: "ru")
    /// Bars 9–12 of a piece in 4/4 with no pickup, in ticks (480 a quarter).
    private let bars9to12 = 15_360.0..<23_040.0
    /// The numbers this iPad kept before the test, put back after it.
    private var keptBefore: Data?

    override func setUp() async throws {
        keptBefore = UserDefaults.standard.data(forKey: TempoRamp.key)
        UserDefaults.standard.removeObject(forKey: TempoRamp.key)
    }

    override func tearDown() async throws {
        if let keptBefore {
            UserDefaults.standard.set(keptBefore, forKey: TempoRamp.key)
        } else {
            UserDefaults.standard.removeObject(forKey: TempoRamp.key)
        }
        keptBefore = nil
    }

    /// PLAY-09: on over bars 9–12, Цикл on and the pace at 0.7×, 0.05× more every second time round, held at 1.0×; a pause keeps it; the hand on the pace, Цикл off and another selection
    /// end it, and the pace stays where it came to. Цикл's words while it runs.
    func testPLAY09TheLoopSpeedsUpEveryNTimesRoundUntilTheHandOrAnotherLoopEndsIt() {
        let player = Player()
        let tempo = player.tempo
        XCTAssertNil(tempo.ramp, "off until turned on")
        XCTAssertEqual(tempo.rampNumbers, TempoRamp(from: 0.7, to: 1.0, step: 0.05, every: 2), "a fresh iPad's numbers")

        player.startRamp()
        XCTAssertNil(tempo.ramp, "nothing selected: no loop to speed up")
        player.apply(.select(bars9to12))
        player.apply(.cycle)
        XCTAssertFalse(player.cycle)
        player.startRamp()
        XCTAssertTrue(player.cycle, "the ramp turns Цикл on")
        XCTAssertEqual(tempo.share, 0.7, "the pace at the start at once")

        // The engine's count of times round, as its position reports carry it: the first only says where it stands.
        tempo.stepRamp(wraps: 0, looping: bars9to12)
        tempo.stepRamp(wraps: 1, looping: bars9to12)
        XCTAssertEqual(tempo.share, 0.7, "once round: not yet")
        tempo.stepRamp(wraps: 2, looping: bars9to12)
        XCTAssertEqual(tempo.share, 0.75, "0.05× more after the second time round")
        XCTAssertEqual(barsText(9, 12, russian), "такты 9–12")

        // Paused, and played again: still the same loop, so the ramp goes on with its count and its pace.
        player.apply(.press, from: PlaybackModel.State(selection: bars9to12, loop: true, tick: 16_000, transport: .playing))
        XCTAssertNotNil(tempo.ramp, "a pause keeps it")
        player.apply(.press, from: PlaybackModel.State(selection: bars9to12, loop: true, tick: 16_000, transport: .stopped))
        XCTAssertNotNil(tempo.ramp)
        XCTAssertEqual(tempo.share, 0.75)
        tempo.stepRamp(wraps: 30, looping: bars9to12)
        XCTAssertEqual(tempo.share, 1.0, "held at the target")
        XCTAssertNotNil(tempo.ramp, "at the target it stays on")

        tempo.share = 0.9
        XCTAssertNil(tempo.ramp, "the hand on the pace ends it")
        XCTAssertEqual(tempo.share, 0.9, "the hand's pace")

        player.startRamp()
        XCTAssertEqual(tempo.share, 0.7, "on again: from its start")
        tempo.stepRamp(wraps: 34, looping: bars9to12)
        XCTAssertEqual(tempo.share, 0.8, "four times round since")
        player.apply(.cycle)
        XCTAssertNil(tempo.ramp, "Цикл off ends it")
        XCTAssertEqual(tempo.share, 0.8, "the pace stays where the ramp brought it")

        player.startRamp()
        XCTAssertTrue(player.cycle)
        player.apply(.select(15_360..<24_960))
        XCTAssertNil(tempo.ramp, "an edge moved: another loop")
        player.startRamp()
        player.apply(.select(nil))
        XCTAssertNil(tempo.ramp, "the selection cleared")
    }

    /// PLAY-09: the numbers chosen are kept on this iPad for the next piece; the ramp itself is not, so each piece opens with
    /// it off. Neither end is pulled past the other.
    func testPLAY09TheNumbersAreKeptOnThisIPadAndEachPieceOpensWithTheRampOff() {
        let first = Player()
        first.tempo.rampNumbers = TempoRamp(from: 0.6, to: 1.1, step: 0.1, every: 4)
        first.apply(.select(bars9to12))
        first.startRamp()
        XCTAssertEqual(first.tempo.share, 0.6)

        let next = Player()
        XCTAssertEqual(next.tempo.rampNumbers, TempoRamp(from: 0.6, to: 1.1, step: 0.1, every: 4), "kept on this iPad")
        XCTAssertNil(next.tempo.ramp, "a piece opens with the ramp off")
        XCTAssertEqual(TempoRamp(from: 0.9).ending(at: 0.5).to, 0.9)
        XCTAssertEqual(TempoRamp(to: 0.8).starting(at: 1.2).from, 0.8)
    }
}
