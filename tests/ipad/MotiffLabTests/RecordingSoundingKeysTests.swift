import XCTest

@testable import MotiffLab

/// The keyboard under the recording's wave (canvas ZV-30): where the keys lie, which sound at a moment, and when it lets go of the hearing.
@MainActor
final class RecordingSoundingKeysTests: XCTestCase {
    /// Hears a C4 from 1 to 2 s and a B1 from 1.5 s to 7 s, both in the first window.
    private struct Engine: RecordingNotesSource {
        let engine = "keys"
        func prepare() {}
        func rest() {}
        func hear(_ window: Range<Int>, of url: URL) -> [HeardSpan] {
            guard window.contains(1_000), window.lowerBound < 0 || window.lowerBound == 0 else { return [] }
            return [HeardSpan(note: HeardNote(key: 60, start: 1_000, end: 2_000, velocity: 80), begins: true, ends: true),
                    HeardSpan(note: HeardNote(key: 35, start: 1_500, end: 7_000, velocity: 80), begins: true, ends: true)]
        }
    }

    private func heard() throws -> RecordingNotes {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("keys-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let sound = folder.appendingPathComponent("take.wav")
        try Data([1, 2, 3]).write(to: sound)
        return RecordingNotes(sound, milliseconds: 30_000, source: Engine(), kept: folder)
    }

    private func until(_ done: () -> Bool) async throws {
        for _ in 0..<200 where !done() { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(done())
    }

    func testTheKeysThatSoundAreLitWhereTheIPadHasHeardAndMoveWithThePitch() async throws {
        let keys = RecordingSoundingKeys()
        let notes = try heard()
        keys.take(notes)
        XCTAssertEqual(notes.state, .resting, "nothing is heard while the keyboard does not show")
        keys.show(true)
        XCTAssertNil(keys.sounding(at: 0), "not heard yet: no key is lit")
        XCTAssertEqual(keys.wait, .hearing)
        try await until { keys.sounding(at: 0) != nil }
        XCTAssertNil(keys.wait)
        XCTAssertEqual(keys.sounding(at: 500), [])
        XCTAssertEqual(keys.sounding(at: 1_600), [60, 35])
        XCTAssertEqual(keys.sounding(at: 2_000), [35])
        XCTAssertEqual(keys.range, RecordingPianoRange(lowest: 24, highest: 79), "the keyboard goes down to the B it lacked, from a C")

        keys.follow(1_600, moved: 2)
        XCTAssertEqual(keys.sounding(at: 1_600), [62, 37])
        keys.follow(1_600, moved: 0)
        XCTAssertEqual(keys.range.lowest, 24, "never smaller again")
    }

    func testHiddenOrAwayItLetsGoOfTheHearing() async throws {
        let keys = RecordingSoundingKeys()
        let notes = try heard()
        keys.take(notes)
        keys.show(true)
        keys.rest()
        XCTAssertEqual(notes.state, .resting)
        keys.follow(1_000, moved: 0)
        XCTAssertEqual(notes.state, .resting, "away, a place that changes asks for nothing")
        keys.show(false)
        keys.show(true)
        keys.take(notes)
        XCTAssertEqual(notes.state, .resting, "nor the keyboard shown, nor a sound that opens")
        keys.wake()
        XCTAssertEqual(notes.state, .hearing)
        keys.show(false)
        XCTAssertEqual(notes.state, .resting)
    }

    func testWhereTheKeysLie() {
        let range = RecordingPianoRange.least
        let size = CGSize(width: 260, height: 100)
        XCTAssertEqual(range.whites.count, 26)
        XCTAssertEqual(range.frame(of: 36, in: size), CGRect(x: 0, y: 0, width: 10, height: 100))
        XCTAssertEqual(range.frame(of: 79, in: size).maxX, 260, accuracy: 0.001)
        XCTAssertEqual(range.frame(of: 48, in: size).minX, 70, accuracy: 0.001)
        XCTAssertEqual(range.frame(of: 37, in: size).midX, 10, accuracy: 0.001, "a black key across the edge of two white ones")
        XCTAssertEqual(range.frame(of: 42, in: size).midX, 40, accuracy: 0.001, "F sharp between F and G")
        XCTAssertEqual(range.holding([21, 108]), RecordingPianoRange(lowest: 21, highest: 108))
        XCTAssertEqual(range.holding([82]).highest, 83, "it ends in a white key")
        XCTAssertEqual(range.holding([5, 120]), range, "keys no piano has change nothing")
    }

    func testTheKeysAreNamedByTheSharp() {
        let names = PolkaKeyNames(whites: ["C", "D", "E", "F", "G", "A", "B"])
        XCTAssertEqual([60, 61, 65, 66, 71].map { names[$0] }, ["C", "C♯", "F", "F♯", "B"])
    }

    /// E-recsound-3: said only over 10 cents, and no more once the pitch is moved to match.
    func testAnUntunedRecordingIsSaidOnlyWhereItMatters() {
        XCTAssertNil(PolkaRecordingTuning.off(nil, moved: 0))
        XCTAssertNil(PolkaRecordingTuning.off(10, moved: 0))
        XCTAssertEqual(PolkaRecordingTuning.off(-20, moved: 0)?.cents, -20)
        XCTAssertEqual(PolkaRecordingTuning.off(-20, moved: 0)?.set, 20)
        XCTAssertNil(PolkaRecordingTuning.off(-20, moved: 20))
        XCTAssertNil(PolkaRecordingTuning.off(0, moved: 30), "a pitch the musician moved on purpose")
    }
}
