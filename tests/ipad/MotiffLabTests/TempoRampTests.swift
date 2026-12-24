import XCTest

@testable import MotiffLab

/// «Постепенно ускорять» (v1.13 plan item 3, E-ramp-1 to E-ramp-9): the rule of the steps, the numbers kept on this iPad,
/// `TempoSetting` the one owner of the pace the ramp writes, the player's loop ending it, and the engine's count of wraps
/// it reads. No audio: the player has no engine here and the engine is driven by hand.
@MainActor
final class TempoRampTests: XCTestCase {
    private let passage = 1920.0..<3840.0

    private func suite() -> UserDefaults {
        let name = "TempoRampTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return defaults
    }

    func off_testThePaceStepsEveryNTimesRoundAndHoldsAtTheTarget() {
        let ramp = TempoRamp()
        XCTAssertEqual([0, 1, 2, 3, 4, 11, 12, 13, 400].map(ramp.pace(after:)), [70, 70, 75, 75, 80, 95, 100, 100, 100])
        XCTAssertEqual(ramp.pace(after: -3), 70)
        let fast = TempoRamp(from: 50, to: 120, step: 10, every: 1)
        XCTAssertEqual([0, 1, 6, 7, 8].map(fast.pace(after:)), [50, 60, 110, 120, 120])
        XCTAssertEqual(TempoRamp(from: 90, to: 100, step: 10, every: 1).pace(after: 1), 100)
    }

    func off_testATargetNotAboveTheStartHoldsAtTheStartAndAStartAtOrAboveTheTargetRaisesIt() {
        // E-ramp-7.
        let below = TempoRamp(from: 90, to: 80)
        XCTAssertEqual(below.target, 90)
        XCTAssertEqual(below.pace(after: 50), 90)
        XCTAssertEqual(TempoRamp(to: 80).starting(at: 90).to, 100)
        XCTAssertEqual(TempoRamp(to: 110).starting(at: 90).to, 110, "a target above the new start stays")
        XCTAssertEqual(TempoRamp(from: 90).toOffered, [100, 110, 120])
        XCTAssertTrue((TempoRamp.fromChoices + TempoRamp.toChoices).allSatisfy(TempoReading.percentRange.contains))
    }

    func off_testTheNumbersAreKeptOnThisIPadAndOnesNotAmongTheChoicesFallBackToTheDefaults() throws {
        let defaults = suite()
        XCTAssertEqual(TempoRamp.kept(in: defaults), TempoRamp(), "70 % to 100 %, +5 % every 2 times round, by default")
        let chosen = TempoRamp(from: 60, to: 110, step: 10, every: 4)
        chosen.keep(in: defaults)
        XCTAssertEqual(TempoRamp.kept(in: defaults), chosen)
        defaults.set(Data(#"{"from": 60, "to": 110, "step": 3, "every": 4}"#.utf8), forKey: TempoRamp.key)
        XCTAssertEqual(TempoRamp.kept(in: defaults), TempoRamp())
        defaults.set(Data("not json".utf8), forKey: TempoRamp.key)
        XCTAssertEqual(TempoRamp.kept(in: defaults), TempoRamp())
    }

    func off_testTheRampSetsItsStartThenStepsOnTheWrapsOfItsPassageOnlyAndLosesNoneMissed() {
        let tempo = TempoSetting(defaults: suite())
        var sent: [Int] = []
        tempo.changed = { sent.append($0) }

        tempo.startRamp(over: passage)
        XCTAssertEqual(tempo.percent, 70, "E-ramp-1: on, the pace goes to the start")
        tempo.stepRamp(wraps: 3, looping: passage)
        XCTAssertEqual(tempo.ramp?.laps, 0, "the first report read only says where the engine's count stands")
        tempo.stepRamp(wraps: 4, looping: passage)
        tempo.stepRamp(wraps: 5, looping: passage)
        XCTAssertEqual(tempo.percent, 75)
        tempo.stepRamp(wraps: 5, looping: passage)
        XCTAssertEqual(tempo.ramp?.laps, 2, "the same count read again is no wrap")
        tempo.stepRamp(wraps: 6, looping: 0..<1920)
        XCTAssertEqual(tempo.ramp?.laps, 2, "a wrap round another passage is not this ramp's")
        tempo.stepRamp(wraps: 10, looping: passage)
        XCTAssertEqual(tempo.ramp?.laps, 6, "reports missed between two polls lose no wrap")
        XCTAssertEqual(tempo.percent, 85)
        tempo.stepRamp(wraps: 40, looping: passage)
        XCTAssertEqual(tempo.percent, 100, "held at the target")
        XCTAssertNotNil(tempo.ramp, "reached, the ramp stays on and holds")
        XCTAssertEqual(sent, [70, 75, 85, 100])
    }

    func off_testTheHandOnThePaceEndsTheRampAndThePaceStaysWhereItIs() {
        let tempo = TempoSetting(defaults: suite())
        tempo.startRamp(over: passage)
        tempo.stepRamp(wraps: 0, looping: passage)
        tempo.stepRamp(wraps: 4, looping: passage)
        XCTAssertEqual(tempo.percent, 80)

        // E-ramp-3: the popover's slider, a step, a typed pace, the assistant's practice and a resume all write `percent`.
        tempo.percent = 82
        XCTAssertNil(tempo.ramp)
        tempo.stepRamp(wraps: 20, looping: passage)
        XCTAssertEqual(tempo.percent, 82)

        tempo.startRamp(over: passage)
        XCTAssertEqual(tempo.percent, 70, "on again: from its start, counted afresh")
        tempo.stepRamp(wraps: 30, looping: passage)
        XCTAssertEqual(tempo.percent, 95, "ten times round since it started again")
        tempo.endRamp()
        XCTAssertNil(tempo.ramp)
        XCTAssertEqual(tempo.percent, 95, "E-ramp-2: turned off, the pace stays where the ramp came to")
    }

    func off_testTheRampEndsWhenTheLoopIsNoLongerItsPassage() {
        let tempo = TempoSetting(defaults: suite())
        tempo.startRamp(over: passage)
        tempo.endRamp(unlessLooping: passage)
        XCTAssertNotNil(tempo.ramp)
        tempo.endRamp(unlessLooping: 0..<1920)
        XCTAssertNil(tempo.ramp, "E-ramp-4: another passage loops")
        tempo.startRamp(over: passage)
        tempo.endRamp(unlessLooping: nil)
        XCTAssertNil(tempo.ramp, "E-ramp-4: nothing loops in the model")
    }

    /// E-ramp-4: what sounds of the ramp's place changed, not the place («+1 перед местом»): the ramp counts on.
    func off_testTheRampGoesOnWhenItsPlaceSoundsWithTheBarBefore() {
        let player = Player()
        player.apply(.select(passage))
        player.startRamp()
        player.tempo.stepRamp(wraps: 0, looping: passage)
        player.tempo.stepRamp(wraps: 3, looping: passage)
        let led = 960.0..<3840.0
        player.resound(led)
        XCTAssertEqual(player.loop, led)
        XCTAssertEqual(player.tempo.ramp?.passage, led)
        XCTAssertEqual(player.tempo.ramp?.laps, 3, "the times round counted stay")
        let pace = player.tempoPercent
        player.tempo.stepRamp(wraps: 3 + player.tempo.rampNumbers.every, looping: led)
        XCTAssertGreaterThan(player.tempoPercent, pace, "and those round what sounds now are counted")
        player.resound(passage)
        XCTAssertEqual(player.tempo.ramp?.passage, passage, "off again: the place alone")
        player.apply(.select(3840..<5760, .new))
        XCTAssertNil(player.tempo.ramp, "another place ends it")
    }

    func off_testNumbersChangedWhileTheRampRunsApplyAtTheTimesRoundCountedAndAreKept() {
        let defaults = suite()
        let tempo = TempoSetting(defaults: defaults)
        tempo.startRamp(over: passage)
        tempo.stepRamp(wraps: 0, looping: passage)
        tempo.stepRamp(wraps: 4, looping: passage)
        XCTAssertEqual(tempo.percent, 80)

        tempo.rampNumbers.step = 10
        XCTAssertEqual(tempo.percent, 90, "E-ramp-6: the four times round at +10 % every 2")
        XCTAssertNotNil(tempo.ramp, "a change of the ramp's own numbers is not the hand on the pace")
        XCTAssertEqual(TempoRamp.kept(in: defaults).step, 10)
        XCTAssertEqual(TempoSetting(defaults: defaults).rampNumbers.step, 10, "kept on this iPad for the next piece")
        XCTAssertNil(TempoSetting(defaults: defaults).ramp, "off by default: the ramp itself is never kept")
    }

    func off_testThePlayerStartsTheRampWithCycleOnAndEndsItWithCycleOffOrAnotherSelection() {
        let player = Player()
        player.startRamp()
        XCTAssertNil(player.tempo.ramp, "no selection, no loop to ramp")

        player.apply(.select(passage))
        player.apply(.cycle)
        XCTAssertFalse(player.cycle)
        player.startRamp()
        XCTAssertTrue(player.cycle, "E-ramp-1: the ramp turns Цикл on")
        XCTAssertEqual(player.tempo.ramp?.passage, passage)
        XCTAssertEqual(player.loop, passage)
        XCTAssertEqual(player.tempoPercent, player.tempo.rampNumbers.from)

        // A lead-in's Play lets the loop go for a moment and loops the selection again: the ramp stays (E-ramp-4).
        player.apply(.place(0))
        XCTAssertTrue(player.leadIn)
        player.apply(.press)
        XCTAssertNotNil(player.tempo.ramp)

        player.apply(.cycle)
        XCTAssertNil(player.tempo.ramp, "E-ramp-4: Цикл off")

        player.startRamp()
        player.apply(.select(3840..<5760))
        XCTAssertNil(player.tempo.ramp, "E-ramp-4: another selection")
        XCTAssertEqual(player.tempoPercent, player.tempo.rampNumbers.from, "the pace stays")

        player.startRamp()
        player.setLoop(0..<960, play: false)
        XCTAssertNil(player.tempo.ramp, "E-ramp-4: another passage told to the engine (a motif heard from Insights)")
    }
}

/// The engine's count of wraps (`PositionReport.laps`), which the ramp reads.
extension PlaybackEngineTests {
    private func lastLaps(_ engine: PlaybackEngine) -> Int? {
        engine.takeReports().compactMap { report -> Int? in
            if case .position(let position) = report { return position.laps }
            return nil
        }.last
    }

    @objc func testTheEngineCountsEveryTimeTheLoopWrapsAndNoneForALoopPlayedOnce() {
        let e = engine()
        source(e, "a", [(0, 240), (480, 240)])
        e.handle(.activeSources(["a"]))
        e.handle(.loop(start: 0, end: 960))
        e.handle(.play)
        // 960 ticks at 120 BPM are two quarters: two and a half times round.
        _ = e.render(frames: frames(Double(quarter) * 5))
        XCTAssertEqual(lastLaps(e), 2)

        let once = engine()
        source(once, "a", [(0, 240)])
        once.handle(.activeSources(["a"]))
        once.handle(.loop(start: 0, end: 960, once: true))
        once.handle(.play)
        _ = once.render(frames: frames(Double(quarter) * 5))
        XCTAssertEqual(lastLaps(once), 0)
    }
}
