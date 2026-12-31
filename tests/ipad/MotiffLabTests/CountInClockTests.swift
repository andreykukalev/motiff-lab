import XCTest

@testable import MotiffLab

/// «Отсчёт» beside the engine (brief 4.4.16): the switch kept for every piece, the beats shown, and a take's count on the
/// metronome's clock, with the metronome's bars after it and the click kept from half a second before the first note.
@MainActor
final class CountInClockTests: XCTestCase {
    private static let rate = 48000

    /// A start on the third eighth of the first full bar of 3/8 at ♩ = 72 and 70 %: «1 2 3 | 1 2».
    private func count(rate: Double = 0.7, beatsPerMinute: Int? = nil) throws -> CountInReport {
        let timeline = PlaybackTimeline(tempos: [.init(at: 0, microsecondsPerQuarter: 833_333)], beats: [],
                                        bars: [.init(start: 0, beatTicks: 240, beatsPerBar: 3, origin: 0, countTicks: 240)], end: 2880)
        return try XCTUnwrap(timeline.count(to: 480, rate: rate, beatsPerMinute: beatsPerMinute))
    }

    /// The frames at which the clock begins to sound, run for `seconds`.
    private func onsets(_ clock: ClickClock, seconds: Double) -> [Int] {
        var found: [Int] = []
        var quiet = Self.rate
        for frame in 0..<Int(seconds * Double(Self.rate)) {
            if clock.sample() == 0 { quiet += 1 } else {
                if quiet > Self.rate / 100 { found.append(frame) }
                quiet = 0
            }
        }
        return found
    }

    func testTheSwitchIsOffUntilTurnedOnAndThenStaysOnForEveryPiece() throws {
        let name = "motiff-count-in-test"
        let store = try XCTUnwrap(UserDefaults(suiteName: name))
        store.removePersistentDomain(forName: name)
        defer { store.removePersistentDomain(forName: name) }
        let countIn = TakeSwitch("motiff.countIn", store: store)
        XCTAssertFalse(countIn.on)
        countIn.on = true
        XCTAssertTrue(TakeSwitch("motiff.countIn", store: store).on)
    }

    func testTheBeatsShownFollowTheSoundAndGoWithTheCount() throws {
        let beats = CountInBeats()
        let report = try count()
        let beat = 60 / 100.8
        beats.show(report, after: -0.01)
        XCTAssertNil(beats.shown?.sounding, "the first click is on its way to the speaker")
        XCTAssertEqual(beats.shown?.count.beats.map(\.number), [1, 2, 3, 1, 2])
        beats.show(report, after: 0.01)
        XCTAssertEqual(beats.shown?.sounding, 0)
        beats.show(report, after: 3.5 * beat)
        XCTAssertEqual(beats.shown?.sounding, 3)
        beats.show(nil)
        XCTAssertNil(beats.shown)
    }

    /// Headphones a fifth of a second behind: the music is in, its last beats are still on their way.
    func testTheCountStandsUntilTheMusicIsHeard() throws {
        let beats = CountInBeats()
        let report = try count()
        beats.show(report, after: report.seconds - 0.25, now: 10)
        beats.show(nil, music: true, now: 10.2)
        XCTAssertEqual(beats.shown?.sounding, 4)
        beats.show(nil, music: true, now: 10.26)
        XCTAssertNil(beats.shown)
        beats.show(report, after: report.seconds - 0.25, now: 20)
        beats.show(nil, now: 20.1)
        XCTAssertNil(beats.shown, "stopped: gone at once")
    }

    func testTheBeatsStandBarByBar() throws {
        XCTAssertEqual(PolkaCountBeats.bars(of: try count().count), [[0, 1, 2], [3, 4]])
    }

    func testATakesCountClicksEveryBeatThenIsSilent() throws {
        let clock = ClickClock()
        clock.start(try count(rate: 1, beatsPerMinute: 120), then: nil)
        guard case .under = clock.counting else { return XCTFail("the count goes") }
        XCTAssertEqual(onsets(clock, seconds: 4).map { ($0 + 5) / 24_000 }, [0, 1, 2, 3, 4], "five eighths of half a second, none on the entry")
        XCTAssertEqual(clock.counting, .over)
        XCTAssertEqual(clock.beat, -1)
    }

    /// The metronome goes on after the count from where the music starts in its bar: here on the third beat.
    func testTheMetronomesBarsGoOnFromTheMusicsPlaceInTheBar() throws {
        let clock = ClickClock()
        clock.take(ClickBar(ClickBarAnswer(parts: 1, levels: [3, 2, 2], cycle: [true])))
        clock.change(bpm: 120)
        let report = try count(rate: 1, beatsPerMinute: 120)
        clock.start(report, then: report.count.into / report.ticksPerSecond)
        XCTAssertEqual(onsets(clock, seconds: 3.75).map { ($0 + 5) / 24_000 }, [0, 1, 2, 3, 4, 5, 6, 7])
        XCTAssertEqual(clock.counting, .over)
        XCTAssertEqual(clock.beat, 1, "the third beat, the first, the second")
        XCTAssertEqual(clock.seconds, 2.25, accuracy: 0.001)
    }

    /// «Только видно»: the bars go in silence and their beats are still told; a count is always heard.
    func testBarsThatAreOnlySeenAreSilentAndTellTheirBeats() throws {
        let clock = ClickClock()
        clock.hear(false)
        clock.start(ClickBar(ClickBarAnswer(parts: 2, levels: [3, 1, 2, 1], cycle: [true, false])), bpm: 120, at: 0)
        XCTAssertNil(clock.beat(at: 100), "no block yet")
        clock.begin(at: 100)
        XCTAssertNil(clock.beat(at: 99.9), "on its way to the ear")
        XCTAssertEqual(clock.beat(at: 100.1), ClickBeat(index: 0, of: 2, sounds: true))
        XCTAssertEqual(onsets(clock, seconds: 0.75), [])
        clock.begin(at: 100.75)
        XCTAssertEqual(clock.beat(at: 100.4), ClickBeat(index: 0, of: 2, sounds: true), "headphones a third of a second behind")
        XCTAssertEqual(clock.beat(at: 100.8), ClickBeat(index: 1, of: 2, sounds: true))
        XCTAssertEqual(clock.beat(at: 101), ClickBeat(index: 0, of: 2, sounds: false), "a bar of silence")
        clock.start(try count(rate: 1, beatsPerMinute: 120), then: nil)
        XCTAssertNil(clock.beat(at: 101))
        XCTAssertEqual(onsets(clock, seconds: 0.4).count, 1)
    }

    func testACountCancelledLeavesNothingBehind() throws {
        let clock = ClickClock()
        clock.start(try count(), then: nil)
        _ = onsets(clock, seconds: 1)
        clock.stop()
        XCTAssertEqual(clock.counting, .none, "cancelled, not come to its end")
        _ = onsets(clock, seconds: 0.2)
        XCTAssertEqual(onsets(clock, seconds: 3), [])
    }

    /// A take keeps the half second before its first note, so its click is heard again from half a second earlier in the
    /// bars: from the end of the turn before where the music starts on a bar's first beat.
    func testATakesClickBeginsHalfASecondBeforeTheMusic() throws {
        let clicking = (bpm: 120, beats: 3, pattern: ClickPattern(), seconds: 0.0)
        XCTAssertEqual(TakeClick(clicking, after: try count(rate: 1, beatsPerMinute: 120), early: 0.5).seconds, 0.5, accuracy: 0.001,
                       "the third beat of 3/8 at 120 is a second into its bar")
        let bar = PlaybackTimeline(tempos: [.init(at: 0, microsecondsPerQuarter: 500_000)], beats: [],
                                   bars: [.init(start: 0, beatTicks: 480, beatsPerBar: 3, origin: 0, countTicks: 480)], end: 1440)
        let whole = try XCTUnwrap(bar.count(to: 0, rate: 1, beatsPerMinute: 120))
        XCTAssertEqual(TakeClick(clicking, after: whole, early: 0.5).seconds, 1, accuracy: 0.001)
    }
}
