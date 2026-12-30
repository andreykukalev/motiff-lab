import XCTest

@testable import MotiffLab

/// «Ускорять по кругу» (E-ramp-1 to E-ramp-10): the rule of the steps in shares of the piece's tempo, the numbers kept on this iPad,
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

    func testThePaceStepsEveryNTimesRoundAndHoldsAtTheTarget() {
        let ramp = TempoRamp()
        XCTAssertEqual([0, 1, 2, 3, 4, 11, 12, 13, 400].map(ramp.pace(after:)), [0.7, 0.7, 0.75, 0.75, 0.8, 0.95, 1, 1, 1])
        XCTAssertEqual(ramp.pace(after: -3), 0.7)
        XCTAssertEqual(ramp.steps, 6)
        XCTAssertEqual(ramp.laps, 14, "«из 14»: twice at each of its seven tempos")
        let fast = TempoRamp(from: 0.5, to: 1.2, step: 0.1, every: 1)
        XCTAssertEqual([0, 1, 6, 7, 8].map(fast.pace(after:)), [0.5, 0.6, 1.1, 1.2, 1.2])
        XCTAssertEqual(TempoRamp(from: 0.9, to: 1, step: 0.1, every: 1).pace(after: 1), 1)
        // From ♪ = 97 of 144 to 113: the last step is what is left.
        let between = TempoRamp(from: 97.0 / 144, to: 113.0 / 144, step: 0.1, every: 1)
        XCTAssertEqual(between.steps, 2)
        XCTAssertEqual(between.pace(after: 2), 113.0 / 144)
    }

    func testATargetNotAboveTheStartHoldsAtTheStartAndNeitherEndPassesTheOther() {
        // E-ramp-7.
        let below = TempoRamp(from: 0.9, to: 0.8)
        XCTAssertEqual(below.target, 0.9)
        XCTAssertEqual(below.steps, 0)
        XCTAssertEqual(below.pace(after: 50), 0.9)
        XCTAssertEqual(TempoRamp(to: 0.8).starting(at: 0.9), TempoRamp(from: 0.8, to: 0.8))
        XCTAssertEqual(TempoRamp(to: 1.1).starting(at: 0.9), TempoRamp(from: 0.9, to: 1.1), "the target stays")
        XCTAssertEqual(TempoRamp(from: 0.9).ending(at: 0.5), TempoRamp(from: 0.9, to: 0.9))
        XCTAssertEqual(TempoRamp().starting(at: 0).from, 0.1, "within the tempo's limits")
        XCTAssertEqual(TempoRamp().ending(at: 9).to, 1.25)
    }

    func testTheNumbersAreKeptOnThisIPadAndOnesNotAmongTheChoicesFallBackToTheDefaults() throws {
        let defaults = suite()
        XCTAssertEqual(TempoRamp.kept(in: defaults), TempoRamp(), "0.7 to 1.0 by 0.05 every 2 times round, by default")
        let chosen = TempoRamp(from: 0.6, to: 1.1, step: 0.1, every: 4)
        chosen.keep(in: defaults)
        XCTAssertEqual(TempoRamp.kept(in: defaults), chosen)
        defaults.set(Data(#"{"from": 0.6, "to": 1.1, "step": 0.03, "every": 4}"#.utf8), forKey: TempoRamp.key)
        XCTAssertEqual(TempoRamp.kept(in: defaults), TempoRamp())
        defaults.set(Data("not json".utf8), forKey: TempoRamp.key)
        XCTAssertEqual(TempoRamp.kept(in: defaults), TempoRamp())
    }

    func testTheRampSetsItsStartThenStepsOnTheWrapsOfItsPassageOnlyAndLosesNoneMissed() {
        let tempo = TempoSetting(defaults: suite())
        var sent: [Double] = []
        tempo.changed = { sent.append($0) }

        tempo.startRamp(over: passage)
        XCTAssertEqual(tempo.share, 0.7, "E-ramp-1: on, the pace goes to the start")
        tempo.stepRamp(wraps: 3, looping: passage)
        XCTAssertEqual(tempo.ramp?.laps, 0, "the first report read only says where the engine's count stands")
        tempo.stepRamp(wraps: 4, looping: passage)
        tempo.stepRamp(wraps: 5, looping: passage)
        XCTAssertEqual(tempo.share, 0.75)
        tempo.stepRamp(wraps: 5, looping: passage)
        XCTAssertEqual(tempo.ramp?.laps, 2, "the same count read again is no wrap")
        tempo.stepRamp(wraps: 6, looping: 0..<1920)
        XCTAssertEqual(tempo.ramp?.laps, 2, "a wrap round another passage is not this ramp's")
        tempo.stepRamp(wraps: 10, looping: passage)
        XCTAssertEqual(tempo.ramp?.laps, 6, "reports missed between two polls lose no wrap")
        XCTAssertEqual(tempo.share, 0.85)
        tempo.stepRamp(wraps: 40, looping: passage)
        XCTAssertEqual(tempo.share, 1, "held at the target")
        XCTAssertNotNil(tempo.ramp, "reached, the ramp stays on and holds")
        XCTAssertEqual(sent, [0.7, 0.75, 0.85, 1])
    }

    func testTheHandOnThePaceEndsTheRampAndThePaceStaysWhereItIs() {
        let tempo = TempoSetting(defaults: suite())
        tempo.startRamp(over: passage)
        tempo.stepRamp(wraps: 0, looping: passage)
        tempo.stepRamp(wraps: 4, looping: passage)
        XCTAssertEqual(tempo.share, 0.8)

        // E-ramp-3: the popover's slider, a step, the assistant's practice and a resume all write `share`.
        tempo.share = 0.82
        XCTAssertNil(tempo.ramp)
        tempo.stepRamp(wraps: 20, looping: passage)
        XCTAssertEqual(tempo.share, 0.82)

        tempo.startRamp(over: passage)
        XCTAssertEqual(tempo.share, 0.7, "on again: from its start, counted afresh")
        tempo.stepRamp(wraps: 30, looping: passage)
        XCTAssertEqual(tempo.share, 0.95, "ten times round since it started again")
        tempo.endRamp()
        XCTAssertNil(tempo.ramp)
        XCTAssertEqual(tempo.share, 0.95, "E-ramp-2: turned off, the pace stays where the ramp came to")
    }

    func testTheRampEndsWhenTheLoopIsNoLongerItsPassage() {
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
    func testTheRampGoesOnWhenItsPlaceSoundsWithTheBarBefore() {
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
        let pace = player.tempo.share
        player.tempo.stepRamp(wraps: 3 + player.tempo.rampNumbers.every, looping: led)
        XCTAssertGreaterThan(player.tempo.share, pace, "and those round what sounds now are counted")
        player.resound(passage)
        XCTAssertEqual(player.tempo.ramp?.passage, passage, "off again: the place alone")
        player.apply(.select(3840..<5760, .new))
        XCTAssertNil(player.tempo.ramp, "another place ends it")
    }

    func testNumbersChangedWhileTheRampRunsApplyAtTheTimesRoundCountedAndAreKept() {
        let defaults = suite()
        let tempo = TempoSetting(defaults: defaults)
        tempo.startRamp(over: passage)
        tempo.stepRamp(wraps: 0, looping: passage)
        tempo.stepRamp(wraps: 4, looping: passage)
        XCTAssertEqual(tempo.share, 0.8)

        tempo.rampNumbers.step = 0.1
        XCTAssertEqual(tempo.share, 0.9, "E-ramp-6: the four times round at 0.1× every 2")
        XCTAssertNotNil(tempo.ramp, "a change of the ramp's own numbers is not the hand on the pace")
        XCTAssertEqual(TempoRamp.kept(in: defaults).step, 0.1)
        XCTAssertEqual(TempoSetting(defaults: defaults).rampNumbers.step, 0.1, "kept on this iPad for the next piece")
        XCTAssertNil(TempoSetting(defaults: defaults).ramp, "off by default: the ramp itself is never kept")
    }

    func testTheTargetPulledOnAfterItWasHeldIsClimbedToAndNotJumpedTo() {
        let tempo = TempoSetting(defaults: suite())
        tempo.startRamp(over: passage)
        tempo.stepRamp(wraps: 0, looping: passage)
        tempo.stepRamp(wraps: 40, looping: passage)
        XCTAssertEqual(tempo.share, 1)
        tempo.rampNumbers.every = 3
        XCTAssertEqual(tempo.share, 1, "held, its other numbers change nothing heard")
        tempo.rampNumbers.every = 2
        tempo.rampNumbers = tempo.rampNumbers.ending(at: 1.25)
        XCTAssertEqual(tempo.share, 1, "E-ramp-6: the times round that held it make no step")
        tempo.stepRamp(wraps: 42, looping: passage)
        XCTAssertEqual(tempo.share, 1.05)
    }

    func testNoStepIsToldBeforeTheFirstThoughTheStartIsNoRoundShare() {
        let tempo = TempoSetting(defaults: suite())
        var told: [TempoRamp.Step] = []
        tempo.stepped = { told.append($0) }
        tempo.rampNumbers = tempo.rampNumbers.starting(at: 97.0 / 144)
        tempo.startRamp(over: passage)
        tempo.stepRamp(wraps: 0, looping: passage)
        tempo.stepRamp(wraps: 1, looping: passage)
        XCTAssertEqual(tempo.share, 97.0 / 144)
        XCTAssertEqual(told, [], "E-ramp-5")
        tempo.stepRamp(wraps: 2, looping: passage)
        XCTAssertEqual(told.count, 1)
    }

    func testThePlayerStartsTheRampWithCycleOnAndEndsItWithCycleOffOrAnotherSelection() {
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
        XCTAssertEqual(player.tempo.share, player.tempo.rampNumbers.from)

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
        XCTAssertEqual(player.tempo.share, player.tempo.rampNumbers.from, "the pace stays")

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
