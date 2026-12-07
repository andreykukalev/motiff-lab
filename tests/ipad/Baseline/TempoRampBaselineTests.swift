import XCTest

@testable import MotiffLab

/// PLAY-09 (docs/ux-baseline.md; the plan of 1.13 «Следом», item 3, Andrei's go of 2026-12-07 10:08 UTC; built in 1.13 by
/// tempo-ramp, #953): «Постепенно ускорять» in Цикл's menu over the selection, off until turned on, 70 % to 100 %, +5 %
/// every 2 times round on a fresh iPad; on, Цикл goes on and the pace to the start; the pace steps on the loop's times round
/// and holds at the target; a pause keeps it; the hand on the pace, Цикл off or another selection ends it, the pace
/// staying where it came to; the numbers kept on this iPad, the ramp never. Taken through the screen's player and its one
/// pace (`TempoSetting`), the engine's count of times round told as its position reports carry it, in Russian; the menu
/// drawn, the hold, the sound and VoiceOver's voice are the device's.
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

    /// PLAY-09: held, Цикл offers «Постепенно ускорять» with its numbers; on over bars 9–12, Цикл on and the pace at 70 %,
    /// +5 % every second time round, held at 100 %; a pause keeps it; the hand on the pace, Цикл off and another selection
    /// end it, and the pace stays where it came to. Цикл's words while it runs.
    func testPLAY09TheLoopSpeedsUpEveryNTimesRoundUntilTheHandOrAnotherLoopEndsIt() {
        let player = Player()
        let tempo = player.tempo
        XCTAssertNil(tempo.ramp, "off until turned on")
        XCTAssertEqual(tempo.rampNumbers, TempoRamp(from: 70, to: 100, step: 5, every: 2), "a fresh iPad's numbers")
        XCTAssertEqual(russian["ramp.title"], "Постепенно ускорять")
        XCTAssertEqual(tempo.rampNumbers.words(russian), "с 70 % до 100 %, +5 % каждые 2 круга")
        XCTAssertEqual(["ramp.from", "ramp.to", "ramp.step", "ramp.often"].map { russian[$0] }, ["Начать с", "Ускорять до", "Шаг", "Как часто"])
        XCTAssertTrue(russian["gestures.loopLine"].contains("Удерживайте, чтобы постепенно ускорять"), "listed in «Жесты»")

        player.startRamp()
        XCTAssertNil(tempo.ramp, "nothing selected: no loop to speed up")
        player.apply(.select(bars9to12))
        player.apply(.cycle)
        XCTAssertFalse(player.cycle)
        player.startRamp()
        XCTAssertTrue(player.cycle, "the ramp turns Цикл on")
        XCTAssertEqual(player.tempoPercent, 70, "the pace at the start at once")

        // The engine's count of times round, as its position reports carry it: the first only says where it stands.
        tempo.stepRamp(wraps: 0, looping: bars9to12)
        tempo.stepRamp(wraps: 1, looping: bars9to12)
        XCTAssertEqual(tempo.percent, 70, "once round: not yet")
        tempo.stepRamp(wraps: 2, looping: bars9to12)
        XCTAssertEqual(tempo.percent, 75, "+5 % after the second time round")
        XCTAssertEqual(barsText(9, 12, russian), "такты 9–12")
        XCTAssertEqual(russian.format("ramp.pace", String(tempo.percent)), "· 75 %", "Цикл: «такты 9–12 · 75 %»")
        XCTAssertEqual(russian.format("ramp.cycleLabel", russian.format("pill.cycle", barsText(9, 12, russian)), "75", "100"),
                       "Цикл · такты 9–12, постепенно ускоряется: сейчас 75 %, до 100 %")
        XCTAssertEqual(russian.format("ramp.stepSpoken", "75"), "Скорость игры 75 %")

        // Paused, and played again: still the same loop, so the ramp goes on with its count and its pace.
        player.apply(.press, from: PlaybackModel.State(selection: bars9to12, loop: true, tick: 16_000, transport: .playing))
        XCTAssertNotNil(tempo.ramp, "a pause keeps it")
        player.apply(.press, from: PlaybackModel.State(selection: bars9to12, loop: true, tick: 16_000, transport: .stopped))
        XCTAssertNotNil(tempo.ramp)
        XCTAssertEqual(tempo.percent, 75)
        tempo.stepRamp(wraps: 30, looping: bars9to12)
        XCTAssertEqual(tempo.percent, 100, "held at the target")
        XCTAssertNotNil(tempo.ramp, "at the target it stays on")
        XCTAssertEqual(russian.format("ramp.reachedSpoken", "100"), "Скорость игры 100 %: цель достигнута")

        player.tempoPercent = 90
        XCTAssertNil(tempo.ramp, "the hand on the pace ends it")
        XCTAssertEqual(player.tempoPercent, 90, "the hand's pace")

        player.startRamp()
        XCTAssertEqual(player.tempoPercent, 70, "on again: from its start")
        tempo.stepRamp(wraps: 34, looping: bars9to12)
        XCTAssertEqual(player.tempoPercent, 80, "four times round since")
        player.apply(.cycle)
        XCTAssertNil(tempo.ramp, "Цикл off ends it")
        XCTAssertEqual(player.tempoPercent, 80, "the pace stays where the ramp brought it")

        player.startRamp()
        XCTAssertTrue(player.cycle)
        player.apply(.select(15_360..<24_960))
        XCTAssertNil(tempo.ramp, "an edge moved: another loop")
        player.startRamp()
        player.apply(.select(nil))
        XCTAssertNil(tempo.ramp, "the selection cleared")
    }

    /// PLAY-09: the numbers chosen are kept on this iPad for the next piece; the ramp itself is not, so each piece opens with
    /// it off. «Ускорять до» offers only targets above the start.
    func testPLAY09TheNumbersAreKeptOnThisIPadAndEachPieceOpensWithTheRampOff() {
        let first = Player()
        first.tempo.rampNumbers = TempoRamp(from: 60, to: 110, step: 10, every: 4)
        XCTAssertEqual(first.tempo.rampNumbers.words(russian), "с 60 % до 110 %, +10 % каждые 4 круга")
        first.apply(.select(bars9to12))
        first.startRamp()
        XCTAssertEqual(first.tempoPercent, 60)

        let next = Player()
        XCTAssertEqual(next.tempo.rampNumbers, TempoRamp(from: 60, to: 110, step: 10, every: 4), "kept on this iPad")
        XCTAssertNil(next.tempo.ramp, "a piece opens with the ramp off")
        XCTAssertEqual(TempoRamp(from: 90).toOffered, [100, 110, 120])
    }
}
