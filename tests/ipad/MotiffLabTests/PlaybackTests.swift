import AVFoundation
import XCTest

@testable import MotiffLab

/// The playback engine (decision record 0019 section 2.1): which notes start on which frames, the tempo, the loop and
/// the scrub.
final class PlaybackEngineTests: XCTestCase {
    let rate = 48_000.0
    let quarter = 24_000 // frames per quarter note at 120 BPM
    let spike = 40 // the test sample is silent but for one spike, this many frames after its start

    /// One sample at middle C: silence with a single spike, so every note shows as one spike in the output.
    private func testRegion() -> SampleRegion {
        var data = [Float](repeating: 0, count: Int(rate))
        data[spike] = 1
        return SampleRegion(pitch: 60, tuneCents: 0, data: data, sampleRate: rate)
    }

    func engine(
        tempos: [PlaybackTimeline.Tempo] = [.init(at: 0, microsecondsPerQuarter: 500_000)],
        beats: [PlaybackTimeline.Beat] = [],
        bars: [PlaybackTimeline.Bar] = [.init(start: 0, beatTicks: 480, beatsPerBar: 4)],
        end: Double = 1920 * 4,
        samples: Bool = true
    ) -> PlaybackEngine {
        let engine = PlaybackEngine(sampleRate: rate)
        if samples {
            engine.handle(.samples([testRegion()]))
        }
        engine.handle(.timeline(PlaybackTimeline(tempos: tempos, beats: beats, bars: bars, end: end)))
        _ = engine.takeReports()
        return engine
    }

    /// Notes as (onset, duration, track) at middle C, full velocity.
    private func source(_ engine: PlaybackEngine, _ id: String, _ notes: [(Double, Double, Int)]) {
        engine.handle(.source(id: id, notes: notes.map { PlaybackNote(onset: $0.0, duration: $0.1, pitch: 60, velocity: 127, track: $0.2) }))
    }

    func source(_ engine: PlaybackEngine, _ id: String, _ notes: [(Double, Double)]) {
        source(engine, id, notes.map { ($0.0, $0.1, 0) })
    }

    /// Frames where a note's spike lands, given as the note's start frame.
    func noteStarts(_ out: [Float]) -> [Int] {
        out.indices.filter { abs(out[$0]) > 0.01 }.map { $0 - spike }
    }

    /// Frames where a sound starts after at least `gap` frames of silence (for metronome clicks).
    func onsets(_ out: [Float], gap: Int = 1000) -> [Int] {
        var found: [Int] = []
        var silent = gap
        for (i, value) in out.enumerated() {
            if abs(value) > 1e-6 {
                if silent >= gap { found.append(i) }
                silent = 0
            } else {
                silent += 1
            }
        }
        return found
    }

    func frames(_ n: Double) -> Int { Int((n / 128).rounded(.up)) * 128 }

    func testNotesStartOnTheirExactFrame() {
        let e = engine()
        source(e, "a", [(0, 240), (480, 240), (720, 120), (1000, 240)])
        e.handle(.activeSources(["a"]))
        e.handle(.play)

        let out = e.render(frames: frames(Double(quarter * 3)))

        // Tick 1000 is 1000/480 quarters: 50 000 frames.
        XCTAssertEqual(noteStarts(out), [0, quarter, quarter * 3 / 2, 50_000])
    }

    func testTempoScalesFrom25To150PercentAndIsClampedToThatRange() {
        let q = Double(quarter)
        let cases: [(Double, Double)] = [(0.5, q * 2), (1.5, q / 1.5), (0.25, q * 4), (3, q / 1.5), (0.1, q * 4)]
        for (value, expected) in cases {
            let e = engine()
            source(e, "a", [(480, 240)])
            e.handle(.activeSources(["a"]))
            e.handle(.rate(value))
            e.handle(.play)

            let out = e.render(frames: frames(Double(quarter * 4 + 1000)))

            XCTAssertEqual(noteStarts(out), [Int(expected.rounded(.up))], "rate \(value)")
        }
    }

    func testTempoChangesApplyAtTheirTick() {
        // 120 BPM, then 240 BPM from beat 2: tick 960 is one quarter at 120 and one at 240.
        let e = engine(tempos: [.init(at: 0, microsecondsPerQuarter: 500_000), .init(at: 480, microsecondsPerQuarter: 250_000)])
        source(e, "a", [(960, 240)])
        e.handle(.activeSources(["a"]))
        e.handle(.play)

        XCTAssertEqual(noteStarts(e.render(frames: frames(Double(quarter * 2)))), [quarter + quarter / 2])
    }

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
        e.handle(.retime(PlaybackTimeline(tempos: [.init(at: 0, microsecondsPerQuarter: 250_000)], beats: [], bars: [.init(start: 0, beatTicks: 480, beatsPerBar: 4)], end: 1920 * 4)))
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

    func testALoopWrapsOnTheExactFrameWithNoGap() {
        let e = engine()
        source(e, "a", [(0, 240), (240, 240), (480, 240)])
        e.handle(.activeSources(["a"]))
        e.handle(.loop(start: 0, end: 480))
        e.handle(.play)

        let out = e.render(frames: frames(Double(quarter * 3 + 100)))

        let half = quarter / 2
        XCTAssertEqual(noteStarts(out), [0, half, quarter, quarter + half, quarter * 2, quarter * 2 + half, quarter * 3])
    }

    func testALoopPlayedOnceStopsAtItsEndBackAtItsStart() {
        // The circle's scale (testing, 2026-11-06): once through, then still, ready to play again from its start.
        let e = engine()
        source(e, "a", [(480, 240), (720, 240), (960, 240)])
        e.handle(.activeSources(["a"]))
        e.handle(.loop(start: 480, end: 960, once: true))
        e.handle(.seek(480))
        e.handle(.play)

        let out = e.render(frames: frames(Double(quarter * 3)))

        XCTAssertEqual(noteStarts(out), [0, quarter / 2])
        XCTAssertEqual(e.transportState, .stopped)
        XCTAssertEqual(e.tick, 480)
    }

    func testALoopNotOnABlockBoundaryKeepsExactTime() {
        // A loop of 100 ticks: 5000 frames, not a multiple of 128.
        let e = engine()
        source(e, "a", [(1000, 50)])
        e.handle(.activeSources(["a"]))
        e.handle(.loop(start: 1000, end: 1100))
        e.handle(.seek(1000))
        e.handle(.play)

        XCTAssertEqual(noteStarts(e.render(frames: frames(5000 * 4 + 100))), [0, 5000, 10_000, 15_000, 20_000])
    }

    func testTheMetronomeClicksEveryBeat() {
        let beats: [PlaybackTimeline.Beat] = [.init(at: 0, downbeat: true), .init(at: 480, downbeat: false), .init(at: 960, downbeat: false), .init(at: 1440, downbeat: false), .init(at: 1920, downbeat: true)]
        let e = engine(beats: beats, samples: false)
        e.handle(.metronome(true))
        e.handle(.play)

        let out = e.render(frames: frames(Double(quarter * 4 + 1000)))

        // A click is a sine starting at phase 0, so it is first heard one frame after its beat.
        XCTAssertEqual(onsets(out), [1, quarter + 1, quarter * 2 + 1, quarter * 3 + 1, quarter * 4 + 1])
    }

    func testMuteAndSoloPerTrack() {
        let cases: [([Int], [Int], [Int])] = [([1], [], [0]), ([], [1], [quarter]), ([], [], [0, quarter]), ([1], [1], [])]
        for (muted, soloed, expected) in cases {
            let e = engine()
            source(e, "a", [(0, 240, 0), (480, 240, 1)])
            e.handle(.activeSources(["a"]))
            e.handle(.tracks(muted: Set(muted), soloed: Set(soloed)))
            e.handle(.play)

            XCTAssertEqual(noteStarts(e.render(frames: frames(Double(quarter * 2)))), expected, "muted \(muted), soloed \(soloed)")
        }
    }

    func testSwitchingSourceKeepsTheMusicalPosition() {
        let e = engine()
        source(e, "original", [(0, 240), (960, 240)])
        source(e, "variation", [(480, 240), (1440, 240)])
        e.handle(.activeSources(["original"]))
        e.handle(.play)

        let first = e.render(frames: frames(Double(quarter) * 1.5))
        let before = e.tick
        e.handle(.activeSources(["variation"]))
        XCTAssertEqual(e.tick, before)
        let second = e.render(frames: frames(Double(quarter) * 2.5), startFrame: first.count)

        XCTAssertEqual(noteStarts(first), [0])
        XCTAssertEqual(noteStarts(second).map { $0 + first.count }, [quarter * 3])
    }

    func testPauseKeepsThePositionAndPlayResumesFromIt() {
        let e = engine()
        source(e, "a", [(960, 240)])
        e.handle(.activeSources(["a"]))
        e.handle(.play)
        _ = e.render(frames: frames(Double(quarter)))
        e.handle(.pause)
        let paused = e.tick
        _ = e.render(frames: frames(Double(quarter)))
        XCTAssertEqual(e.tick, paused)

        e.handle(.play)
        let out = e.render(frames: frames(Double(quarter * 2)))

        XCTAssertEqual(noteStarts(out), [Int(((960 - paused) * Double(quarter) / 480).rounded(.up))])
    }

    /// One bar looping, a short note on each beat: what the playhead moved on the roll plays (v0.2).
    private func loopedBar(rate: Double = 1) -> PlaybackEngine {
        let e = engine()
        source(e, "a", [(0, 120), (480, 120), (960, 120), (1440, 120)])
        e.handle(.activeSources(["a"]))
        e.handle(.rate(rate))
        e.handle(.loop(start: 0, end: 1920))
        return e
    }

    func testThePlayheadDraggedWhilePlayingPlaysOnFromThereKeepingTheLoopAndTheTempo() {
        let e = loopedBar(rate: 0.5)
        e.handle(.play)
        let before = e.render(frames: frames(Double(quarter) / 2))
        e.handle(.seek(1200))

        let out = e.render(frames: frames(Double(quarter) * 5.5), startFrame: before.count)

        // At half the tempo a quarter takes two: the beat at 1440, the loop's start again after its end, then its second beat.
        XCTAssertEqual(noteStarts(out), [quarter, quarter * 3, quarter * 5])
        XCTAssertEqual(e.transportState, .playing)
    }

    func testThePlayheadMovedWhilePausedWaitsThereAndPlayGoesOnFromItNotFromTheLoopsStart() {
        let e = loopedBar()
        e.handle(.play)
        let before = e.render(frames: frames(Double(quarter) * 1.5))
        e.handle(.pause)
        e.handle(.seek(1300))
        _ = e.render(frames: frames(Double(quarter)), startFrame: before.count)
        XCTAssertEqual(e.tick, 1300)
        XCTAssertEqual(e.transportState, .stopped)

        e.handle(.play)
        let out = e.render(frames: 60_000)

        // 140 ticks to the beat at 1440, then 480 to the loop's end and its start again, then its second beat.
        XCTAssertEqual(noteStarts(out), [7_000, 31_000, 55_000])
    }

    func testPausedInsideALoopPlayResumesWhereItPausedNotAtTheLoopsStart() {
        let e = loopedBar()
        e.handle(.play)
        _ = e.render(frames: frames(Double(quarter) * 1.25))
        e.handle(.pause)
        let paused = e.tick
        XCTAssertGreaterThan(paused, 480)

        e.handle(.play)
        let starts = noteStarts(e.render(frames: frames(Double(quarter))))

        // The next beat, 960, from where it paused (to the frame), not the loop's start at 0.
        XCTAssertEqual(starts.count, 1)
        XCTAssertEqual(Double(starts.first ?? 0), (960 - paused) * Double(quarter) / 480, accuracy: 1)
    }

    func testPlaybackStopsAtTheEndAndReportsIt() {
        let e = engine(end: 960)
        source(e, "a", [(0, 240)])
        e.handle(.activeSources(["a"]))
        e.handle(.play)

        _ = e.render(frames: frames(Double(quarter * 3)))

        XCTAssertEqual(e.transportState, .stopped)
        XCTAssertEqual(e.tick, 0)
        XCTAssertTrue(e.takeReports().contains(.ended(tick: 960)))
    }

    func testPositionsAreReportedAbout30TimesASecondWithTheirFrame() {
        let e = engine()
        e.handle(.source(id: "a", notes: []))
        e.handle(.activeSources(["a"]))
        e.handle(.play)
        _ = e.takeReports()

        _ = e.render(frames: frames(rate))

        let positions = e.takeReports().compactMap { report -> PositionReport? in
            if case .position(let position) = report { return position }
            return nil
        }
        XCTAssertTrue((29...31).contains(positions.count), "\(positions.count) reports")
        for position in positions {
            XCTAssertEqual(position.state, .playing)
            XCTAssertEqual(position.tick, Double(position.frame) * 480 / Double(quarter), accuracy: 1e-6)
            XCTAssertEqual(position.ticksPerSecond, 960, accuracy: 1e-9)
        }
    }

    func testTheVoiceCountStaysBounded() {
        let e = engine()
        source(e, "a", (0..<400).map { (Double($0), 1920.0) })
        e.handle(.activeSources(["a"]))
        e.handle(.play)

        _ = e.render(frames: frames(Double(quarter)))

        XCTAssertLessThanOrEqual(e.voiceCount, PlaybackEngine.maxVoices)
    }

    func testALiveNoteSoundsAtOnceAndStopsWhenReleased() {
        let e = engine()
        e.handle(.noteOn(pitch: 60, velocity: 100))
        XCTAssertEqual(noteStarts(e.render(frames: 128)), [0])
        e.handle(.noteOff(pitch: 60))
        let after = e.render(frames: 128 * 200)
        XCTAssertTrue(after[(128 * 100)...].allSatisfy { abs($0) < 1e-3 }, "a released note fades out")
    }

    func testASampleAtAnotherRateStillPlaysInTune() {
        // A sample decoded at 44.1 kHz read at 48 kHz: its own pitch steps 44.1/48 of a frame each frame.
        let e = PlaybackEngine(sampleRate: rate)
        var data = [Float](repeating: 0, count: 44_100)
        data[441] = 1
        e.handle(.samples([SampleRegion(pitch: 60, tuneCents: 0, data: data, sampleRate: 44_100)]))
        e.handle(.noteOn(pitch: 60, velocity: 127))
        let out = e.render(frames: 1024)
        // 441 sample frames at 44.1 kHz are 10 ms: 480 output frames, spread over the two frames either side.
        let loudest = out.indices.max { abs(out[$0]) < abs(out[$1]) }
        XCTAssertEqual(Double(loudest ?? 0), 480, accuracy: 1)
    }

    // MARK: - Scrubbing (#495 UX-09): the notes a dragged playhead passes

    /// Notes as (onset, duration, pitch), full velocity, on track 0, made the one active source.
    private func chords(_ engine: PlaybackEngine, _ notes: [(Double, Double, Int)]) {
        engine.handle(.source(id: "a", notes: notes.map { PlaybackNote(onset: $0.0, duration: $0.1, pitch: $0.2, velocity: 127, track: 0) }))
        engine.handle(.activeSources(["a"]))
    }

    /// An engine whose sample sounds steadily for four seconds, so how long a voice is held shows in the output.
    private func sustained() -> PlaybackEngine {
        let e = engine(samples: false)
        e.handle(.samples([SampleRegion(pitch: 60, tuneCents: 0, data: [Float](repeating: 0.5, count: Int(rate) * 4), sampleRate: rate)]))
        return e
    }

    func testADragForwardSoundsTheStartsItPassesAndGoesThereItsFirstMoveTheNoteItLeavesToo() {
        let e = engine()
        chords(e, [(0, 240, 60), (480, 240, 62), (960, 240, 64), (1440, 240, 65)])
        e.handle(.scrub(from: 0, to: 1000))

        XCTAssertEqual(e.tick, 1000)
        XCTAssertEqual(e.transportState, .stopped)
        XCTAssertEqual(e.voiceCount, 3, "the starts at 480 and 960, and the note under the playhead as the drag begins (#582 item 12)")
        XCTAssertFalse(noteStarts(e.render(frames: 1024)).isEmpty, "the first move's sound at once")
        e.handle(.scrub(from: 1000, to: 1500))
        XCTAssertEqual(e.voiceCount, 4, "then only the start at 1440: the place a later move leaves is behind it")
    }

    func testADragBackSoundsTheStartsItPassesTheOtherWay() {
        let e = engine()
        chords(e, [(0, 240, 60), (480, 240, 62), (960, 240, 64), (1440, 240, 65)])
        e.handle(.scrub(from: 1440, to: 480))

        XCTAssertEqual(e.tick, 480)
        XCTAssertEqual(e.voiceCount, 3, "back, the place reached sounds, and on the first move the one it leaves: 1440, 960 and 480")
        e.handle(.scrub(from: 480, to: 100))
        XCTAssertEqual(e.voiceCount, 3, "a later move back does not strike the place it leaves again")
        e.handle(.scrub(from: 100, to: 0))
        XCTAssertEqual(e.voiceCount, 4, "the start at 0")
    }

    /// The rule of what sounds, on the case file Golden/scrub.json.
    func testTheScrubRuleAnswersEveryCaseAsTheWebDoes() throws {
        let url = try XCTUnwrap(Bundle(for: PlaybackEngineTests.self).url(forResource: "scrub", withExtension: "json"), "the case file is bundled with the tests")
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual((file["groups"] as? NSNumber)?.intValue, PlaybackEngine.scrubGroups)
        let cases = try XCTUnwrap(file["cases"] as? [[String: Any]])
        XCTAssertGreaterThanOrEqual(cases.count, 10, "the case file is read whole")
        for one in cases {
            let name = one["name"] as? String ?? "?"
            let onsets = try XCTUnwrap(one["onsets"] as? [NSNumber], name).map(\.doubleValue)
            let from = try XCTUnwrap(one["from"] as? NSNumber, name).doubleValue
            let to = try XCTUnwrap(one["to"] as? NSNumber, name).doubleValue
            let opening = try XCTUnwrap(one["opening"] as? Bool, name)
            let expected = try XCTUnwrap(one["strikes"] as? [[String: NSNumber]], name)
            let strikes = PlaybackEngine.scrubStrikes(onsets, from: from, to: to, opening: opening)
            XCTAssertEqual(strikes.map(\.onset), expected.compactMap { $0["onset"]?.doubleValue }, "\(name): the starts, in the order reached")
            for (strike, want) in zip(strikes, expected) {
                XCTAssertEqual(strike.at, want["at"]?.doubleValue ?? -1, accuracy: 1e-9, "\(name): how far through the move")
            }
        }
    }

    func testTheStartsOneMovePassesSoundOneAfterAnotherNotAsAChord() {
        let e = engine()
        chords(e, [(480, 240, 60), (600, 240, 60), (720, 240, 60)])
        e.handle(.scrub(from: 0, to: 100))
        _ = e.render(frames: 1024)
        // A view's frame later the drag passes three sixteenths at once: they sound in their order over that frame.
        e.handle(.scrub(from: 100, to: 800))
        let starts = noteStarts(e.render(frames: 2048))

        XCTAssertEqual(starts.count, 3, "each its own strike, a key struck again too (#582 item 12)")
        XCTAssertEqual(starts, starts.sorted())
        XCTAssertEqual(Set(starts).count, 3, "never two at once")
        XCTAssertLessThanOrEqual(starts.last ?? .max, 1024, "all within the time the move took")
        XCTAssertEqual(starts.first ?? -1, Int((380.0 / 700 * 1024).rounded()), "each where the playhead reached it")
    }

    func testAPutDownPlayheadSoundsNothingItJumpedOverAndItsFirstMoveTheNoteItLeaves() {
        let e = engine()
        chords(e, [(0, 240, 60), (480, 240, 60), (960, 240, 60), (1440, 240, 60)])
        // A long press seeks (PlaybackModel's jump), then the drag moves on.
        e.handle(.seek(960))
        XCTAssertTrue(noteStarts(e.render(frames: 4096)).isEmpty, "nothing between")
        e.handle(.scrub(from: 960, to: 1000))
        XCTAssertEqual(noteStarts(e.render(frames: 1024)).count, 1, "the note it was put on")
    }

    func testAChordADragPassesSoundsWhole() {
        let e = engine()
        chords(e, [(480, 240, 60), (480, 240, 64), (480, 240, 67), (960, 240, 72)])
        e.handle(.scrub(from: 0, to: 600))

        XCTAssertEqual(e.voiceCount, 3)
    }

    func testAFastDragStrikesOnlyTheStartsNearestWhereItWent() {
        let e = engine()
        chords(e, (1...20).map { (Double($0 * 120), 120.0, 40 + $0) })
        e.handle(.scrub(from: 0, to: 2400))

        XCTAssertEqual(e.voiceCount, PlaybackEngine.scrubGroups)
    }

    func testMutedTracksAndTheMetronomeStaySilentWhileADragScrubs() {
        let beats: [PlaybackTimeline.Beat] = [.init(at: 0, downbeat: true), .init(at: 480, downbeat: false), .init(at: 960, downbeat: false)]
        let e = engine(beats: beats, samples: false)
        e.handle(.metronome(true))
        e.handle(.scrub(from: 0, to: 1000))
        XCTAssertTrue(e.render(frames: 4096).allSatisfy { $0 == 0 }, "no click")

        let muted = engine()
        muted.handle(.source(id: "a", notes: [PlaybackNote(onset: 480, duration: 240, pitch: 60, velocity: 127, track: 1)]))
        muted.handle(.activeSources(["a"]))
        muted.handle(.tracks(muted: [1], soloed: []))
        muted.handle(.scrub(from: 0, to: 1000))
        XCTAssertEqual(muted.voiceCount, 0)
    }

    func testANoteADragStrikesSoundsItsLengthAtMostASecondAndAHalfThenFades() {
        // 240 ticks at 120 BPM are a quarter of a second; 3840 are four seconds, held a second and a half.
        for (duration, held) in [(240.0, 0.25), (3840.0, PlaybackEngine.scrubSeconds)] {
            let e = sustained()
            chords(e, [(480, duration, 60)])
            e.handle(.scrub(from: 0, to: 480))
            let out = e.render(frames: frames(rate * (held + 0.6)))
            let full = abs(out[Int(rate * 0.01)])

            XCTAssertGreaterThan(full, 0, "\(duration): it sounds")
            XCTAssertEqual(abs(out[Int(rate * (held - 0.01))]), full, accuracy: full * 0.01, "\(duration): held its length")
            XCTAssertLessThan(abs(out[Int(rate * (held + 0.5))]), full * 0.05, "\(duration): then fading")
            _ = e.render(frames: frames(rate))
            XCTAssertEqual(e.voiceCount, 0, "\(duration): no voice hangs")
        }
    }

    func testLettingGoFadesWhatTheDragSounds() {
        let e = sustained()
        chords(e, [(480, 3840, 60)])
        e.handle(.scrub(from: 0, to: 480))
        let before = e.render(frames: frames(rate * 0.1))
        e.handle(.scrubEnd)
        let after = e.render(frames: frames(rate * 0.6))

        XCTAssertLessThan(abs(after[after.count - 1]), abs(before[before.count - 1]) * 0.05)
        _ = e.render(frames: frames(rate))
        XCTAssertEqual(e.voiceCount, 0)
        XCTAssertEqual(e.tick, 480, "the position stays where the drag left it")
    }

    func testADragIsIgnoredWhilePlaying() {
        let e = engine()
        chords(e, [(0, 1920, 60), (960, 240, 64)])
        e.handle(.play)
        _ = e.render(frames: frames(Double(quarter)))
        let tick = e.tick
        let voices = e.voiceCount

        e.handle(.scrub(from: tick, to: 1500))

        XCTAssertEqual(e.tick, tick)
        XCTAssertEqual(e.voiceCount, voices)
    }

    func testPlayAfterADragStartsCleanFromWhereItWent() {
        let e = engine()
        // Past the end of the notes it struck, so playback has none of them still sounding to strike again. The note
        // played next is middle C, the test sample's own pitch, so its spike lands `spike` frames after its start.
        chords(e, [(480, 240, 62), (960, 240, 64), (1440, 240, 60)])
        e.handle(.scrub(from: 0, to: 1250))
        _ = e.render(frames: 1024)
        e.handle(.play)

        let out = e.render(frames: frames(Double(quarter * 2)))

        XCTAssertEqual(noteStarts(out), [Int(((1440 - 1250) * Double(quarter) / 480).rounded(.up))], "the piece's next note, on its frame")
    }

    func testThePlayAfterADragFadesItsNotes() {
        let e = sustained()
        chords(e, [(480, 3840, 60)])
        // Dragged past the note's end: playback from there has nothing of its own to sound.
        e.handle(.scrub(from: 0, to: 4400))
        let before = e.render(frames: frames(rate * 0.1))
        e.handle(.play)
        let after = e.render(frames: frames(rate * 0.6))

        XCTAssertLessThan(abs(after[after.count - 1]), abs(before[before.count - 1]) * 0.05)
    }
}

/// The piano, the playback score from music-core, and the project files.
final class PianoAndProjectTests: XCTestCase {
    func testThePianoIsTheWebAppsThirtySamples() throws {
        let regions = try Piano.load()
        XCTAssertEqual(regions.count, 30)
        XCTAssertEqual(regions.first?.pitch, 21)
        XCTAssertEqual(regions.last?.pitch, 108)
        for region in regions {
            XCTAssertGreaterThan(region.data.count, Int(region.sampleRate), "sample \(region.pitch) is over a second long")
            // Trimmed to the attack: the sound starts within its first 5 ms.
            let peak = region.data.map(abs).max() ?? 0
            let start = region.data.firstIndex { abs($0) > peak * 0.003 } ?? .max
            XCTAssertLessThan(start, Int(region.sampleRate * 0.005), "sample \(region.pitch)")
        }
    }

    func testTheExamplesPlaybackScoreComesFromMusicCore() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let answer = await MusicCore.run { () -> String in
            let opened = facadeObject(MusicCore.open(fileName: example.fileName, data: example.data))
            let piece = (opened?["piece"] as? NSNumber)?.int32Value ?? 0
            defer { MusicCore.close(piece: piece) }
            return MusicCore.call(piece: piece, "playback")
        }
        let score = try XCTUnwrap(PlaybackScore.read(answer), answer)
        XCTAssertGreaterThan(score.notes.count, 600)
        XCTAssertFalse(score.timeline.tempos.isEmpty)
        XCTAssertFalse(score.timeline.bars.isEmpty)
        XCTAssertGreaterThan(score.timeline.end, 0)
        XCTAssertTrue(score.notes.allSatisfy { (21...108).contains($0.pitch) && $0.duration > 0 })
        // Each beat names its bar and beat (v0.5.2): the pill and the roll write the position as bar.beat.
        XCTAssertEqual(score.barBeats.marks.count, score.timeline.beats.count)
        XCTAssertEqual(score.barBeats.at(0)?.beat, score.barBeats.marks.first?.place.beat)
    }

    func testAPieceSavedAsAProjectFileOpensAgainAsItself() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let example = try XCTUnwrap(KitPiece.example)
        let first = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        let url = ProjectFiles.newURL(for: "Für Elise", in: folder)
        XCTAssertEqual(url.lastPathComponent, "Für Elise.motiff.json")
        try await ProjectFiles.save(piece: first.id, to: url)
        _ = await MusicCore.run { MusicCore.close(piece: first.id) }

        // The next piece of the same title gets its own file.
        XCTAssertEqual(ProjectFiles.newURL(for: "Für Elise", in: folder).lastPathComponent, "Für Elise 2.motiff.json")
        XCTAssertEqual(ProjectFiles.newURL(for: "a/b: c", in: folder).lastPathComponent, "a b  c.motiff.json")

        let listed = ProjectFiles.list(in: folder)
        XCTAssertEqual(listed.map(\.title), ["Für Elise"])
        XCTAssertTrue(ProjectFiles.isInFolder(url, folder: folder))

        let again = try await OpenPiece.open(fileName: url.lastPathComponent, data: Data(contentsOf: url), language: "en").get()
        defer { _ = MusicCore.close(piece: again.id) }
        XCTAssertEqual(again.title, "Für Elise")
        XCTAssertEqual(again.pages.count, first.pages.count)
        let file = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(file["version"] as? Int, 19)
    }
}

/// Where the playhead may go when the player moves it on the roll (v0.2): inside the loop, before its end.
final class PlayheadPlaceTests: XCTestCase {
    func testThePlayheadStaysInsideTheLoopBeforeItsEnd() {
        let loop = 1920.0..<3840.0
        XCTAssertEqual(Player.place(2400, inside: loop), 2400)
        XCTAssertEqual(Player.place(100, inside: loop), 1920)
        XCTAssertEqual(Player.place(9000, inside: loop), 3839, "never on the loop's end, where playing would run past it")
    }

    func testWithNoLoopThePlayheadGoesAnywhereFromTheStart() {
        XCTAssertEqual(Player.place(-5, inside: nil), 0)
        XCTAssertEqual(Player.place(5000, inside: nil), 5000)
        XCTAssertEqual(Player.place(700, inside: 960.0..<960.0), 700, "an empty loop is no loop")
    }
}
