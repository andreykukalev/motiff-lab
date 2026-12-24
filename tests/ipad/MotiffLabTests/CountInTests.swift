import XCTest

@testable import MotiffLab

/// The count before the music (brief 4.4.16): which beats, how long before the start, in each meter, with an upbeat and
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

    private func count(to tick: Double, _ bars: [PlaybackTimeline.Bar]) throws -> [CountIn.Beat] {
        try XCTUnwrap(CountIn(to: tick, bars: bars)).beats
    }

    private func beats(_ pairs: [(Int, Double)]) -> [CountIn.Beat] {
        pairs.map { CountIn.Beat(before: $0.1, number: $0.0) }
    }

    func off_testOneFullBarInTheBeatEachMeterCounts() throws {
        let meters: [(String, [PlaybackTimeline.Bar], [(Int, Double)])] = [
            ("2/4", Self.bars(2, of: 480, count: 480), [(1, 960), (2, 480)]),
            ("3/4", Self.bars(3, of: 480, count: 480), [(1, 1440), (2, 960), (3, 480)]),
            ("4/4", Self.bars(4, of: 480, count: 480), [(1, 1920), (2, 1440), (3, 960), (4, 480)]),
            ("3/8", Self.bars(3, of: 240, count: 240), [(1, 720), (2, 480), (3, 240)]),
            ("6/8", Self.bars(6, of: 240, count: 720), [(1, 1440), (2, 720)]),
            ("2/2", Self.bars(2, of: 960, count: 960), [(1, 1920), (2, 960)]),
        ]
        for (meter, bars, expected) in meters {
            XCTAssertEqual(try count(to: 0, bars), beats(expected), "\(meter) from the start")
            XCTAssertEqual(try count(to: bars[2].start, bars), beats(expected), "\(meter) from bar 3")
        }
    }

    func off_testAStartInsideABarIsCountedOnToItsBeat() throws {
        // The third eighth of 3/8: «1 2 3 | 1 2», the music on 3.
        XCTAssertEqual(try count(to: 720 + 480, Self.bars(3, of: 240, count: 240)),
                       beats([(1, 1200), (2, 960), (3, 720), (1, 480), (2, 240)]))
        // The fourth eighth of 6/8 is its second beat.
        XCTAssertEqual(try count(to: 720, Self.bars(6, of: 240, count: 720)), beats([(1, 2160), (2, 1440), (1, 720)]))
        // An eighth after the second quarter of 4/4: up to the last beat before it, the music in its own time.
        XCTAssertEqual(try count(to: 720, Self.bars(4, of: 480, count: 480)),
                       beats([(1, 2640), (2, 2160), (3, 1680), (4, 1200), (1, 720), (2, 240)]))
    }

    func off_testAnUpbeatIsCountedAsTheEndOfItsFullBar() throws {
        // «К Элизе»: an eighth before 3/8 comes in on 3.
        XCTAssertEqual(try count(to: 0, Self.bars(3, of: 240, count: 240, pickup: 240)),
                       beats([(1, 1200), (2, 960), (3, 720), (1, 480), (2, 240)]))
        // A quarter before 4/4 comes in on 4, an eighth before 2/2 after its 2.
        XCTAssertEqual(try count(to: 0, Self.bars(4, of: 480, count: 480, pickup: 480)).map(\.number), [1, 2, 3, 4, 1, 2, 3])
        XCTAssertEqual(try count(to: 0, Self.bars(2, of: 960, count: 960, pickup: 240)),
                       beats([(1, 3600), (2, 2640), (1, 1680), (2, 720)]))
    }

    func off_testNoBarsMeanNoCountAndTheFirstBeatIsHigher() throws {
        XCTAssertNil(CountIn(to: 0, bars: []))
        XCTAssertNil(CountIn(to: 0, bars: [.init(start: 0, beatTicks: 480, beatsPerBar: 4)]), "no beat to count in")
        XCTAssertEqual(try count(to: 480, Self.bars(2, of: 480, count: 480)).map(\.level), [.first, .beat, .first])
    }

    func off_testTheBeatHeardIsTheLastOneBegun() throws {
        let count = try XCTUnwrap(CountIn(to: 0, bars: Self.bars(3, of: 480, count: 480)))
        XCTAssertEqual(count.length, 1440)
        XCTAssertNil(count.sounding(left: 1441), "on its way to the speaker")
        XCTAssertEqual(count.sounding(left: 1440), 0)
        XCTAssertEqual(count.sounding(left: 961), 0)
        XCTAssertEqual(count.sounding(left: 960), 1)
        XCTAssertEqual(count.sounding(left: 0), 2)
        let report = CountInReport(count: count, left: 960, ticksPerSecond: 960)
        XCTAssertEqual(report.heard(after: 0), 1)
        XCTAssertEqual(report.heard(after: -0.1), 0, "the speaker is behind the engine")
        XCTAssertEqual(report.heard(after: 0.5), 2)
    }
}

/// The engine's count-in: exact to the frame, as its notes and clicks are.
extension PlaybackEngineTests {
    /// 3/8 at 120 quarters a minute, an eighth 12 000 frames; notes on bar 2's three eighths.
    private func counting() -> PlaybackEngine {
        let e = engine(bars: CountInTests.bars(3, of: 240, count: 240))
        source(e, "a", [(720, 240), (960, 240), (1200, 240)])
        e.handle(.activeSources(["a"]))
        return e
    }

    func off_testTheMusicComesInAsTheCountEndsAtEverySpeed() {
        for speed in [0.25, 0.7, 1.5] {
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

    func off_testThePositionWaitsWhileItCountsAndTheReportsTellTheBeat() throws {
        let e = counting()
        e.handle(.seek(720))
        e.handle(.start(counted: true))
        _ = e.render(frames: 12_000 + 2_000, block: 100)

        let report = try XCTUnwrap(lastPosition(e))
        XCTAssertEqual(report.state, .playing, "Play shows stop while it counts")
        XCTAssertEqual(report.tick, 720)
        XCTAssertEqual(report.ticksPerSecond, 0)
        XCTAssertEqual(report.countIn?.count.beats.map(\.number), [1, 2, 3])
        XCTAssertEqual(report.countIn?.heard(after: 0), 1)

        _ = e.render(frames: 24_000, block: 100)
        let playing = try XCTUnwrap(lastPosition(e))
        XCTAssertNil(playing.countIn)
        XCTAssertGreaterThan(playing.tick, 720)
    }

    func off_testAPauseInTheMiddleOfTheCountLetsItGoAndNothingPlays() {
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

    func off_testANewPlaceSpeedOrTempoStartsTheCountAgain() {
        let half = 128 * 140 // 17 920 frames, into the second beat.
        let changes: [(String, EngineMessage, Int)] = [
            ("place", .seek(960), 4 * 12_000), ("speed", .rate(0.5), 3 * 24_000),
            ("tempo", .timeline(PlaybackTimeline(tempos: [.init(at: 0, microsecondsPerQuarter: 250_000)], beats: [],
                                                 bars: CountInTests.bars(3, of: 240, count: 240), end: 7680)), 3 * 6_000),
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

    func off_testARepeatGoesRoundWithNoCount() {
        let e = counting()
        e.handle(.activeSources([]))
        e.handle(.loop(start: 720, end: 1440))
        e.handle(.start(counted: true))

        XCTAssertEqual(onsets(e.render(frames: frames(12_000 * 10))), [1, 12_001, 24_001])
        XCTAssertGreaterThan(lastPosition(e)?.laps ?? 0, 0)
    }

    func off_testPlayWithNoBarsKnownStartsAtOnce() {
        let e = engine(bars: [])
        source(e, "a", [(0, 240)])
        e.handle(.activeSources(["a"]))
        e.handle(.start(counted: true))

        XCTAssertEqual(noteStarts(e.render(frames: 1024)), [0])
    }

    /// A note held over the start sounds as the music comes in, not a block before.
    func off_testANoteHeldOverTheStartIsStruckAsTheMusicComesIn() {
        let e = engine(bars: CountInTests.bars(2, of: 480, count: 480))
        source(e, "a", [(480, 960)])
        e.handle(.activeSources(["a"]))
        e.handle(.seek(960))
        e.handle(.start(counted: true))

        let out = e.render(frames: frames(Double(quarter * 2 + 500)), block: 100)
        XCTAssertLessThan(out[(quarter * 2 - 200)..<(quarter * 2 + 40)].map(abs).max() ?? 1, 0.01)
        XCTAssertGreaterThan(out[quarter * 2 + 40], 0.3)
    }
}
