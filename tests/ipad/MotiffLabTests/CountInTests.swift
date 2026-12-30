import XCTest

@testable import MotiffLab

/// The count before the music (kit rules, «Отсчёт»): which beats, how long before the start, in each meter, with an upbeat and
/// from inside a bar; and the engine that sounds it, comes in on time at any speed, and starts it again or lets it go.
final class CountInTests: XCTestCase {
    /// A meter's bars as music-core answers them: `pickup` ticks of an upbeat, then full bars.
    static func bars(_ beats: Double, of beat: Double, count: Double, pickup: Double = 0, full: Int = 4) -> [PlaybackTimeline.Bar] {
        let length = beats * beat
        func bar(_ start: Double, _ origin: Double) -> PlaybackTimeline.Bar {
            .init(start: start, beatTicks: beat, beatsPerBar: beats, origin: origin, countTicks: count)
        }
        return (pickup > 0 ? [bar(0, pickup - length)] : []) + (0..<full).map { bar(pickup + Double($0) * length, pickup + Double($0) * length) }
    }

    private func count(to tick: Double, _ bars: [PlaybackTimeline.Bar], ticksPerSecond: Double = 960) throws -> CountIn {
        try XCTUnwrap(CountIn(to: tick, bars: bars, ticksPerSecond: ticksPerSecond))
    }

    private func numbers(to tick: Double, _ bars: [PlaybackTimeline.Bar]) throws -> [Int] {
        try count(to: tick, bars).beats.map(\.number)
    }

    /// Kit rules, «Отсчёт»: two or three beats to a bar are counted for two bars, four and more for one.
    func testTheCountIsAlwaysAsLongInOneMeter() throws {
        let meters: [(String, [PlaybackTimeline.Bar], [Int], Double)] = [
            ("2/4", Self.bars(2, of: 480, count: 480), [1, 2, 1, 2], 1920),
            ("3/4", Self.bars(3, of: 480, count: 480), [1, 2, 3, 1, 2, 3], 2880),
            ("4/4", Self.bars(4, of: 480, count: 480), [1, 2, 3, 4], 1920),
            ("3/8", Self.bars(3, of: 240, count: 240), [1, 2, 3, 1, 2, 3], 1440),
            ("6/8", Self.bars(6, of: 240, count: 720), [1, 2, 1, 2], 2880),
            ("2/2", Self.bars(2, of: 960, count: 960), [1, 2, 1, 2], 3840),
        ]
        for (meter, bars, expected, length) in meters {
            for start in [0, bars[2].start] {
                let count = try count(to: start, bars)
                XCTAssertEqual(count.beats.map(\.number), expected, "\(meter) from \(start)")
                XCTAssertEqual(count.length, length, "\(meter) from \(start)")
                XCTAssertFalse(count.entersInside, meter)
            }
        }
    }

    func testAStartInsideABarComesInOnItsBeatOfTheLastBarCounted() throws {
        // The third eighth of 3/8, «К Элизе» 4.3: «1 2 3 | 1 2», the music on 3.
        let third = try count(to: 720 + 480, Self.bars(3, of: 240, count: 240))
        XCTAssertEqual(third.beats, [(1, 1200), (2, 960), (3, 720), (1, 480), (2, 240)].map { CountIn.Beat(before: $0.1, number: $0.0) })
        XCTAssertTrue(third.entersInside)
        // The fourth eighth of 6/8 is its second beat.
        XCTAssertEqual(try numbers(to: 720, Self.bars(6, of: 240, count: 720)), [1, 2, 1])
        // The third quarter of 4/4: one bar, the music on 3; an eighth after its second, up to the last beat before it.
        XCTAssertEqual(try numbers(to: 960, Self.bars(4, of: 480, count: 480)), [1, 2])
        XCTAssertEqual(try numbers(to: 720, Self.bars(4, of: 480, count: 480)), [1, 2])
    }

    /// Paused just after a downbeat: as from the bar's start, then «1».
    func testAStartInsideTheFirstBeatHasTheWholeCountBeforeIt() throws {
        let four = try count(to: 1920 + 50, Self.bars(4, of: 480, count: 480))
        XCTAssertEqual(four.beats.map(\.number), [1, 2, 3, 4, 1])
        XCTAssertEqual(four.length, 1920 + 50)
        XCTAssertEqual(try numbers(to: 720 + 50, Self.bars(3, of: 240, count: 240)), [1, 2, 3, 1, 2, 3, 1])
        XCTAssertEqual(try count(to: 1920.4, Self.bars(4, of: 480, count: 480)).beats.map(\.number), [1, 2, 3, 4], "the bar's own start")
    }

    func testAnUpbeatIsCountedAsTheEndOfItsFullBar() throws {
        // «К Элизе»: an eighth before 3/8 comes in on 3.
        XCTAssertEqual(try numbers(to: 0, Self.bars(3, of: 240, count: 240, pickup: 240)), [1, 2, 3, 1, 2])
        // A quarter before 4/4 comes in on 4, an eighth before 2/2 after its 2.
        XCTAssertEqual(try numbers(to: 0, Self.bars(4, of: 480, count: 480, pickup: 480)), [1, 2, 3])
        XCTAssertEqual(try numbers(to: 0, Self.bars(2, of: 960, count: 960, pickup: 240)), [1, 2, 1, 2])
    }

    func testNoBarsMeanNoCount() {
        XCTAssertNil(CountIn(to: 0, bars: [], ticksPerSecond: 960))
        XCTAssertNil(CountIn(to: 0, bars: [.init(start: 0, beatTicks: 480, beatsPerBar: 4)], ticksPerSecond: 960), "no beat to count in")
    }

    /// 2/2 at ♩ = 60: a beat of two seconds has a quiet click in its middle, none after the music has come in.
    func testABeatLongerThanASecondClicksQuietlyInItsMiddle() throws {
        let slow = Self.bars(2, of: 960, count: 960)
        let whole = try count(to: 0, slow, ticksPerSecond: 480)
        XCTAssertTrue(whole.halved)
        XCTAssertEqual(whole.clicks.map(\.level), [.first, .part, .beat, .part, .first, .part, .beat, .part])
        XCTAssertEqual(whole.clicks.map(\.before), stride(from: 3840, to: 0, by: -480).map { $0 })
        XCTAssertEqual(try count(to: 0, slow, ticksPerSecond: 960).clicks.map(\.level), [.first, .beat, .first, .beat], "a second is not longer than one")
        XCTAssertEqual(try count(to: 1200, slow, ticksPerSecond: 480).clicks.last, CountIn.Click(before: 240, level: .beat),
                       "nothing between the last beat and music that comes in before its middle")
    }

    func testTheBeatHeardIsTheLastOneBegun() throws {
        let count = try count(to: 0, Self.bars(4, of: 480, count: 480))
        XCTAssertEqual(count.length, 1920)
        XCTAssertNil(count.sounding(left: 1921), "on its way to the speaker")
        XCTAssertEqual(count.sounding(left: 1920), 0)
        XCTAssertEqual(count.sounding(left: 1441), 0)
        XCTAssertEqual(count.sounding(left: 1440), 1)
        XCTAssertEqual(count.sounding(left: 0), 3)
        let report = CountInReport(count: count, left: 1440, ticksPerSecond: 960)
        XCTAssertEqual(report.heard(after: 0), 1)
        XCTAssertEqual(report.heard(after: -0.1), 0, "the speaker is behind the engine")
        XCTAssertEqual(report.heard(after: 0.5), 2)
    }
}

/// The engine's count-in: exact to the frame, as its notes and clicks are.
extension PlaybackEngineTests {
    /// 3/8 at 120 quarters a minute, an eighth 12 000 frames, its count six of them; notes on bar 2's three eighths.
    private func counting() -> PlaybackEngine {
        let e = engine(bars: CountInTests.bars(3, of: 240, count: 240))
        source(e, "a", [(720, 240), (960, 240), (1200, 240)])
        e.handle(.activeSources(["a"]))
        return e
    }

    func testTheMusicComesInAsTheCountEndsAtEverySpeed() {
        for speed in [0.25, 0.7, 1.25] {
            let eighth = 12_000 / speed
            func frame(_ beats: Int) -> Int { Int((Double(beats) * eighth - 1e-6).rounded(.up)) }
            let clicks = counting(), notes = counting()
            for e in [clicks, notes] {
                if e === clicks { e.handle(.activeSources([])) }
                e.handle(.metronome(ClickTrack(at: [720, 960, 1200], levels: [3, 2, 2], starts: [true, false, false])))
                e.handle(.rate(speed))
                e.handle(.seek(960))
                e.handle(.start(counted: true))
            }
            // Bar 2's second eighth: «1 2 3 | 1», the music on 2, and the metronome goes on with it.
            XCTAssertEqual(onsets(clicks.render(frames: frames(eighth * 5.5))), (0...5).map { frame($0) + 1 }, "clicks at \(speed)")
            let sound = notes.render(frames: frames(eighth * 5.5))
            for beat in [4, 5] {
                XCTAssertGreaterThan(sound[frame(beat) + 40], 0.3, "the note at beat \(beat) on its frame at \(speed)")
            }
        }
    }

    func testThePositionWaitsWhileItCountsAndTheReportsTellTheBeat() throws {
        let e = counting()
        e.handle(.seek(720))
        e.handle(.start(counted: true))
        _ = e.render(frames: 12_000 + 2_000, block: 100)

        let report = try XCTUnwrap(lastPosition(e))
        XCTAssertEqual(report.state, .playing, "Play shows stop while it counts")
        XCTAssertEqual(report.tick, 720)
        XCTAssertEqual(report.ticksPerSecond, 0)
        XCTAssertEqual(report.countIn?.count.beats.map(\.number), [1, 2, 3, 1, 2, 3])
        XCTAssertEqual(report.countIn?.heard(after: 0), 1)

        _ = e.render(frames: 60_000, block: 100)
        let playing = try XCTUnwrap(lastPosition(e))
        XCTAssertNil(playing.countIn)
        XCTAssertGreaterThan(playing.tick, 720)
    }

    func testAPauseInTheMiddleOfTheCountLetsItGoAndNothingPlays() {
        let e = counting()
        e.handle(.seek(720))
        e.handle(.start(counted: true))
        _ = e.render(frames: 128 * 150)
        e.handle(.pause)
        _ = e.render(frames: 128 * 20)

        XCTAssertTrue(e.render(frames: 128 * 400).allSatisfy { abs($0) < 1e-6 })
        XCTAssertEqual(e.transportState, .stopped)
        XCTAssertEqual(e.tick, 720)
        XCTAssertNil(lastPosition(e)?.countIn)
    }

    func testANewPlaceSpeedOrTempoStartsTheCountAgain() {
        let half = 128 * 140 // 17 920 frames, into the second beat.
        let changes: [(String, EngineMessage, Int)] = [
            ("place", .seek(960), 4 * 12_000), ("speed", .rate(0.5), 6 * 24_000),
            ("tempo", .timeline(PlaybackTimeline(tempos: [.init(at: 0, microsecondsPerQuarter: 250_000)], beats: [],
                                                 bars: CountInTests.bars(3, of: 240, count: 240), end: 7680)), 6 * 6_000),
        ]
        for (what, change, wait) in changes {
            let e = counting()
            e.handle(.seek(720))
            e.handle(.start(counted: true))
            _ = e.render(frames: half)
            e.handle(change)
            XCTAssertEqual(e.voiceCount, 0, "\(what): nothing is struck")
            _ = e.render(frames: wait / 128 * 128)
            XCTAssertEqual(e.voiceCount, 0, "\(what): still counting")
            _ = e.render(frames: 256)
            XCTAssertEqual(e.voiceCount, 1, "\(what): the note comes in after the whole count")
        }
    }

    func testARepeatGoesRoundWithNoCount() {
        let e = counting()
        e.handle(.activeSources([]))
        e.handle(.loop(start: 720, end: 1440))
        e.handle(.start(counted: true))

        XCTAssertEqual(onsets(e.render(frames: frames(12_000 * 14))), (0..<6).map { 12_000 * $0 + 1 })
        XCTAssertGreaterThan(lastPosition(e)?.laps ?? 0, 0)
    }

    func testPlayWithNoBarsKnownStartsAtOnce() {
        let e = engine(bars: [])
        source(e, "a", [(0, 240)])
        e.handle(.activeSources(["a"]))
        e.handle(.start(counted: true))

        XCTAssertEqual(noteStarts(e.render(frames: 1024)), [0])
    }

    /// A note held over the start sounds as the music comes in, not a block before.
    func testANoteHeldOverTheStartIsStruckAsTheMusicComesIn() {
        let e = engine(bars: CountInTests.bars(2, of: 480, count: 480))
        source(e, "a", [(480, 960)])
        e.handle(.activeSources(["a"]))
        e.handle(.seek(960))
        e.handle(.start(counted: true))

        let out = e.render(frames: frames(Double(quarter * 4 + 500)), block: 100)
        XCTAssertLessThan(out[(quarter * 4 - 200)..<(quarter * 4 + 40)].map(abs).max() ?? 1, 0.01)
        XCTAssertGreaterThan(out[quarter * 4 + 40], 0.3)
    }

    /// A count at a tenth of the speed: an eighth of 2.5 s has its quiet click between, to the frame.
    func testALongBeatOfTheCountHasItsQuietClickBetween() {
        let e = counting()
        e.handle(.activeSources([]))
        e.handle(.rate(0.1))
        e.handle(.start(counted: true))
        XCTAssertEqual(onsets(e.render(frames: frames(120_000 * 7))), (0..<12).map { 60_000 * $0 + 1 })
    }

    // MARK: - «Когда щёлкает» and the beats for the dots

    /// 2/4 at 120, clicked on every beat, as «Только отсчёт» or «Только видно» marks it.
    private func clicking(fades: Bool = false, heard: Bool = true, cycle: [Bool] = [true]) -> PlaybackEngine {
        let e = engine(bars: CountInTests.bars(2, of: 480, count: 480, full: 8))
        var track = ClickTrack(at: (0..<16).map { Double($0) * 480 }, levels: (0..<16).map { $0 % 2 == 0 ? 3 : 2 },
                               starts: (0..<16).map { $0 % 2 == 0 }, cycle: cycle)
        (track.fades, track.heard) = (fades, heard)
        e.handle(.metronome(track))
        return e
    }

    private func beats(_ e: PlaybackEngine) -> [(beat: ClickBeat, frame: Int)] {
        e.takeReports().compactMap { report in
            if case .beat(let beat, let frame) = report { (beat, frame) } else { nil }
        }
    }

    func testOnlyTheCountFadesWithinTheFirstBarOfTheMusicAndItsDotsGoHollow() {
        let e = clicking(fades: true)
        e.handle(.start(counted: true))
        let out = e.render(frames: frames(Double(quarter * 8)))
        XCTAssertEqual(onsets(out), (0..<6).map { quarter * $0 + 1 }, "two bars of the count, the first bar of the music, then silence")
        func loudest(_ beat: Int) -> Float { out[(quarter * beat)..<(quarter * beat + 2_000)].map(abs).max() ?? 0 }
        XCTAssertLessThan(loudest(4), loudest(0) * 0.7)
        XCTAssertLessThan(loudest(5), loudest(4) * 0.7)
        XCTAssertEqual(beats(e).map(\.beat.sounds), [true, true, false, false])
    }

    /// At a tempo whose beats fall between frames the music begins a part of a frame late: the bar after is silent all the same.
    func testTheFadeEndsWithItsBarAtATempoBetweenFrames() {
        for speed in [0.42, 0.495, 0.525, 0.8417] {
            let e = clicking(fades: true)
            e.handle(.rate(speed))
            e.handle(.start(counted: true))
            _ = e.render(frames: frames(Double(quarter) * 7.5 / speed))
            XCTAssertEqual(beats(e).map(\.beat.sounds), [true, true, false, false], "at \(speed)")
        }
    }

    func testOnlyTheCountGoesOnFadingRoundAPlaceShorterThanABar() {
        let e = clicking(fades: true)
        e.handle(.loop(start: 0, end: 480))
        e.handle(.start(counted: true))
        XCTAssertEqual(onsets(e.render(frames: frames(Double(quarter * 9)))), (0..<6).map { quarter * $0 + 1 })
    }

    func testOnlyTheCountIsSilentWhereNothingWasCounted() {
        let e = clicking(fades: true)
        e.handle(.play)
        XCTAssertEqual(onsets(e.render(frames: frames(Double(quarter * 3 - 200)))), [])
        XCTAssertEqual(beats(e).map(\.beat.sounds), [false, false, false])
    }

    func testOnlySeenHasNoClickInTheCountOrTheMusicAndTellsEveryBeat() {
        let e = clicking(heard: false)
        e.handle(.start(counted: true))
        XCTAssertEqual(onsets(e.render(frames: frames(Double(quarter * 7 - 200)), startFrame: 5_000)), [])
        let told = beats(e)
        XCTAssertEqual(told.map(\.beat), [0, 1, 0].map { ClickBeat(index: $0, of: 2, sounds: true) })
        XCTAssertEqual(told.map(\.frame), [4, 5, 6].map { 5_000 + quarter * $0 }, "each at its own frame")
    }

    func testABarOfSilenceTellsItsBeatsAsSilentAndTheMetersBeatsWhateverClicks() {
        let e = engine(bars: CountInTests.bars(6, of: 240, count: 720, pickup: 720))
        // Only the first beat of a bar clicks, every second bar silent; an upbeat of a beat before them.
        e.handle(.metronome(ClickTrack(at: [0, 720, 2160, 3600], levels: [0, 3, 3, 3], starts: [false, true, true, true], cycle: [true, false])))
        e.handle(.play)
        _ = e.render(frames: frames(Double(quarter) * 7.4))
        XCTAssertEqual(beats(e).map(\.beat), [(1, true), (0, true), (1, true), (0, false), (1, false)].map { ClickBeat(index: $0.0, of: 2, sounds: $0.1) })
    }

    func testNoBeatIsToldWithoutTheMetronome() {
        let e = clicking()
        e.handle(.metronome(nil))
        e.handle(.play)
        _ = e.render(frames: frames(Double(quarter * 3)))
        XCTAssertTrue(beats(e).isEmpty)
    }
}
