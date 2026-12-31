import XCTest
@testable import MotiffLab

/// Which sounds of a recording show as it is drawn closer and farther, and where each ends (#1453; tests 51 and 53; canvas ZV-13, ZV-35).
final class RecordingAttacksTests: XCTestCase {
    private func note(_ start: Int, _ velocity: Int, key: Int = 60) -> HeardNote {
        HeardNote(key: key, start: start, end: start + 50, velocity: velocity)
    }

    private func attacks(_ notes: [HeardNote], heard: [Range<Int>] = [0..<10_000]) -> RecordingAttacks {
        RecordingAttacks(notes: notes, heard: heard)
    }

    func testKeysStruckTogetherAreOneStartAsStrongAsThemAll() {
        let chord = attacks([note(1_040, 30, key: 64), note(1_000, 40), note(1_099, 10, key: 67), note(1_100, 50)])
        XCTAssertEqual(chord.all, [.init(at: 1_000, strength: 40 * 40 + 30 * 30 + 10 * 10), .init(at: 1_100, strength: 2_500)])
    }

    func testAWeakStartGoesIntoTheStrongOneBesideItAndComesBackCloser() {
        let sounds = attacks([note(1_000, 90), note(1_150, 40), note(2_000, 60)])
        XCTAssertEqual(sounds.shown(apart: 200).all, [1_000..<2_000, 2_000..<10_000], "as many sounds as humps (ZV-35)")
        XCTAssertEqual(sounds.shown(apart: 150).all, [1_000..<1_150, 1_150..<2_000, 2_000..<10_000], "closer it is a sound of its own")
        XCTAssertEqual(attacks([note(1_000, 40), note(1_150, 90)]).shown(apart: 200).all, [1_150..<10_000], "the strong one shows wherever it is")
    }

    func testTheStrongestAreChosenFirstSoAChainKeepsItsEnds() {
        let chain = attacks([note(1_000, 80), note(1_120, 70), note(1_240, 60)])
        XCTAssertEqual(chain.shown(apart: 200).all.map(\.lowerBound), [1_000, 1_240], "the middle one is too near the first, the last only to it")
        XCTAssertEqual(attacks([note(1_000, 50), note(1_120, 50)]).shown(apart: 200).all.map(\.lowerBound), [1_000], "of two alike the earlier")
    }

    func testStartsAreNeverNearerThanATenthOfASecond() {
        XCTAssertEqual(attacks([note(1_000, 90), note(1_099, 90)]).shown(apart: 1).all.count, 1)
        XCTAssertEqual(attacks([note(1_000, 90), note(1_100, 90)]).shown(apart: 1).all.count, 2)
    }

    /// Whatever the starts and the scale: no two too near, and none left out that has room.
    func testAtAnyScaleTheRuleHolds() {
        var seed: UInt64 = 7
        func next(_ most: Int) -> Int {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int(seed >> 33) % most
        }
        let sounds = attacks((0..<400).map { _ in note(next(60_000), 1 + next(127)) }, heard: [0..<60_000])
        for apart in [100, 137, 220, 900] {
            let starts = sounds.shown(apart: apart).all.map(\.lowerBound)
            XCTAssertTrue(zip(starts, starts.dropFirst()).allSatisfy { $1 - $0 >= apart }, "\(apart)")
            XCTAssertTrue(sounds.all.allSatisfy { attack in starts.contains { abs($0 - attack.at) < apart } }, "\(apart)")
        }
    }

    func testNothingIsKnownWhereNothingWasHeard() {
        let step = HearingWindows.step
        func span(_ start: Int) -> HeardSpan { HeardSpan(note: note(start, 80), begins: true, ends: true) }
        let sounds = RecordingAttacks(windows: [0: [span(500), span(9_000)], 1: [span(step + 500)], 3: [span(3 * step + 500)]], length: 3 * step + 2_000)
        XCTAssertEqual(sounds.heard, [0..<2 * step, 3 * step..<3 * step + 2_000])
        let shown = sounds.shown(apart: 200)
        XCTAssertEqual(shown.all, [500..<9_000, 9_000..<step + 500, step + 500..<2 * step, 3 * step + 500..<3 * step + 2_000])
        XCTAssertNil(shown.hump(at: 400), "before the first start")
        XCTAssertNil(shown.hump(at: 2 * step + 100), "not heard yet")
        XCTAssertEqual(shown.hump(at: 9_000)?.lowerBound, 9_000)
        XCTAssertEqual(RecordingAttacks(windows: [0: []], length: 5_000).shown(apart: 200), .none, "a long pedal has no sounds")
    }

    func testTheSoundsBeside() {
        let shown = attacks([note(1_000, 80), note(2_000, 80), note(3_000, 80)]).shown(apart: 200)
        XCTAssertEqual(shown.next(after: 1_000)?.lowerBound, 2_000)
        XCTAssertEqual(shown.previous(before: 2_000)?.lowerBound, 1_000)
        XCTAssertNil(shown.previous(before: 1_000))
        XCTAssertNil(shown.next(after: 3_000))
        XCTAssertEqual(shown.nearest(to: 0)?.lowerBound, 1_000)
        XCTAssertEqual(shown.starts(in: 1_000..<3_000).map(\.lowerBound), [1_000, 2_000])
        XCTAssertTrue(shown.starts(in: 1_001..<2_000).isEmpty)
        XCTAssertEqual(shown.start(near: 2_100, within: 100), 2_000)
        XCTAssertEqual(shown.start(near: 1_900, within: 100), 2_000)
        XCTAssertNil(shown.start(near: 2_101, within: 100))
        XCTAssertNil(RecordingHumps.none.nearest(to: 0))
    }

    /// Canvas ZV-35: one hump for a sound, the weak start under its tail, the next one's rise left to the next.
    func testTheWaveHasOneHumpForASound() {
        let wave = RecordingWave(levels: [5, 80, 60, 20, 45, 30, 10, 40, 90, 70], window: 100)
        let shown = attacks([note(100, 90), note(400, 40), note(800, 90)], heard: [0..<1_000])
        XCTAssertEqual(wave.humped(shown.shown(apart: 500)).levels, [5, 80, 60, 45, 45, 30, 30, 30, 90, 70])
        XCTAssertEqual(wave.humped(shown.shown(apart: 100)).levels, [5, 80, 60, 20, 45, 30, 30, 30, 90, 70], "closer it has a hump of its own")
        XCTAssertEqual(wave.humped(.none), wave)
    }
}
