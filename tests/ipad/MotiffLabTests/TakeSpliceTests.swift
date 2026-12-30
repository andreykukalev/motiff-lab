import XCTest

@testable import MotiffLab

/// The stretches of a take between its pauses made one sound (`Playback/TakeSplice.swift`; note 1.34, PR 03: «без разрыва и щелчка»): every
/// sample heard is there once, in order, and neither a pause nor the ends jump.
final class TakeSpliceTests: XCTestCase {
    /// A steady loud sound in the uneven portions a microphone gives.
    private func splice(_ stretches: [[Int]]) -> [Float] {
        var splice = TakeSplice(rate: 48_000), out: [Float] = []
        for portions in stretches {
            for count in portions { out += splice.take([Float](repeating: 1, count: count)) }
            out += splice.end()
        }
        return out
    }

    func testNothingIsAddedOrLeftOut() {
        XCTAssertEqual(splice([[1024, 7, 0, 4096]]).count, 5127)
        XCTAssertEqual(splice([[1024, 1024], [3, 1024]]).count, 3075)
        XCTAssertEqual(splice([[]]), [])
    }

    func testAPauseRisesAndFallsAndDoesNotClick() {
        let sound = splice([[1024, 1024], [2048]])
        XCTAssertEqual([sound.first, sound.last], [0, 0])
        let jumps = zip(sound, sound.dropFirst()).map { abs($0 - $1) }
        XCTAssertLessThan(jumps.max() ?? 1, 0.01, "480 samples to rise, and the same to fall")
        XCTAssertEqual(sound[1024], 1, "between the ends the sound is as it was")
        XCTAssertEqual(sound[2047], 0, accuracy: 0.001)
        XCTAssertEqual(sound[2048], 0, accuracy: 0.001)
        XCTAssertEqual(sound[2048 + 600], 1)
    }

    /// A stretch shorter than the two slopes stays under both.
    func testAStretchOfAMomentDoesNotClickEither() {
        let sound = splice([[300]])
        XCTAssertEqual(sound.count, 300)
        let jumps = zip([0] + sound, sound + [0]).map { abs($0 - $1) }
        XCTAssertLessThan(jumps.max() ?? 1, 0.01)
    }
}
