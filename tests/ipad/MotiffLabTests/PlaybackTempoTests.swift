import XCTest

@testable import MotiffLab

/// The playback engine's tempo while a piece stays open (v1.7.1): a tempo set plays on from the place, and the speed
/// slows a recording's beat-by-beat tempo map evenly. In their own file beside PlaybackTests.swift, whose helpers they use.
extension PlaybackEngineTests {
    /// v1.7.1: the piece's tempo set while it plays (its notes' timeline sent again) leaves the music playing on from where
    /// it was, looping what looped, only faster or slower; before, it stopped and went back to the start.
    func testATimelineRetimedWhilePlayingPlaysOnFromThereKeepingTheLoop() {
        let e = engine()
        source(e, "a", [(0, 240), (480, 240), (960, 240), (1440, 240)])
        e.handle(.activeSources(["a"]))
        e.handle(.loop(start: 480, end: 1920))
        e.handle(.seek(480))
        e.handle(.play)
        let before = e.render(frames: frames(Double(quarter) / 2))
        // Twice as fast: 250 000 µs a quarter.
        e.handle(.timeline(PlaybackTimeline(tempos: [.init(at: 0, microsecondsPerQuarter: 250_000)], beats: [], bars: [.init(start: 0, beatTicks: 480, beatsPerBar: 4)], end: 1920 * 4)))
        source(e, "a", [(0, 240), (480, 240), (960, 240), (1440, 240)])
        XCTAssertEqual(e.transportState, .playing)
        let at = e.tick

        let out = e.render(frames: frames(Double(quarter) * 1.5), startFrame: before.count)

        XCTAssertGreaterThan(at, 480, "the place stays")
        // From the place on at the new tempo: the beat at 960, then 1440, then the loop's start again after its end.
        let quick = Double(quarter) / 2
        let first = (960 - at) / 480 * quick
        let starts = noteStarts(out)
        XCTAssertEqual(starts.count, 3)
        for (start, expected) in zip(starts, [first, first + quick, first + quick * 2]) {
            XCTAssertEqual(Double(start), expected, accuracy: 1)
        }
    }

    /// The speed over a recording's notes, whose tempo changes every beat (a beat-by-beat map, inferred): half the speed
    /// takes each beat twice as long, whatever its own tempo.
    func testHalfTheSpeedSlowsEveryBeatOfATempoMapThatChangesEachBeat() {
        let tempos: [PlaybackTimeline.Tempo] = [500_000, 400_000, 600_000, 500_000].enumerated().map { .init(at: Double($0.offset * 480), microsecondsPerQuarter: $0.element) }
        let e = engine(tempos: tempos)
        source(e, "a", [(1440, 240)])
        e.handle(.activeSources(["a"]))
        e.handle(.rate(0.5))
        e.handle(.play)

        let out = e.render(frames: frames(Double(quarter) * 8))

        // At full speed the beats take 24 000, 19 200 and 28 800 frames: 72 000 to tick 1440; at half speed twice that.
        let starts = noteStarts(out)
        XCTAssertEqual(starts.count, 1)
        XCTAssertEqual(Double(starts.first ?? 0), 144_000, accuracy: 1)
    }

    /// The tempo «Авто» of the falling notes goes by (E-fall-13): the one written where the place starts, whatever comes later in it.
    func testATimelineSaysHowFastItsTicksGoByAtAPlace() {
        let slowing = PlaybackTimeline(tempos: [.init(at: 0, microsecondsPerQuarter: 500_000), .init(at: 960, microsecondsPerQuarter: 1_000_000)],
                                       beats: [], bars: [], end: 1920)

        XCTAssertEqual(slowing.ticksPerSecond(at: 0), 960)
        XCTAssertEqual(slowing.ticksPerSecond(at: 959), 960)
        XCTAssertEqual(slowing.ticksPerSecond(at: 960), 480)
        XCTAssertNil(PlaybackTimeline(tempos: [], beats: [], bars: [], end: 1920).ticksPerSecond(at: 0))
    }
}
