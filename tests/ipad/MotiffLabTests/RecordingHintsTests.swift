import XCTest

@testable import MotiffLab

/// The hints to the recording's segment (canvas ZV-18 to ZV-24): when they are asked for, when they close, and what each marks on the keys.
@MainActor
final class RecordingHintsTests: XCTestCase {
    /// Hears a C4 from 1 to 2 s, in the first window.
    private struct Engine: RecordingNotesSource {
        let engine = "hints"
        func prepare() {}
        func rest() {}
        func hear(_ window: Range<Int>, of url: URL) -> [HeardSpan] {
            window.contains(1_000) ? [HeardSpan(note: HeardNote(key: 60, start: 1_000, end: 2_000, velocity: 80), begins: true, ends: true)] : []
        }
    }

    /// Music-core's part: keeps what it was asked and answers `answer`.
    private final class Core {
        var asked: [[String: Any]] = []
        var answer: RecordingHintsAnswer?
    }

    private static let bass = RecordingHintsAnswer.Bass(text: "bass", why: "", places: [
        .init(startMs: 0, key: 45, name: "A", chord: "Am", keys: [45, 60, 64]), .init(startMs: 1_000, key: 40, name: "E", chord: "E", keys: [40, 56]),
    ])
    private static let answer = RecordingHintsAnswer(
        names: [], region: .init(text: "region", why: "", low: 36, high: 84), first: .init(text: "first", why: "", keys: [57, 60]),
        home: .init(text: "home", why: "", classes: [0, 4, 9], home: 9, choices: []), bass: bass
    )

    private let core = Core()

    private func made() throws -> (hints: RecordingHints, notes: RecordingNotes) {
        core.answer = Self.answer
        let hints = RecordingHints { [core] request in
            core.asked.append(facadeObject(request) ?? [:])
            return core.answer
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("hints-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let sound = folder.appendingPathComponent("take.wav")
        try Data([1, 2, 3]).write(to: sound)
        let notes = RecordingNotes(sound, milliseconds: 30_000, source: Engine(), kept: folder)
        hints.take(notes)
        return (hints, notes)
    }

    func testNothingIsHeardUntilThePanelShowsAndThenTheSegmentIsAskedAbout() async throws {
        let (hints, notes) = try made()
        hints.look(.init(stretch: 500..<3_000, moved: 2, names: [.init(start: 500, end: 900, name: "Am")]))
        XCTAssertEqual(notes.state, .resting)
        hints.show(true)
        XCTAssertEqual(hints.wait, .hearing)
        await until { hints.answer != nil }
        XCTAssertNil(hints.wait)
        XCTAssertEqual(core.asked.count, 1)
        XCTAssertEqual(core.asked.first?["notes"] as? [Int], [60, 1_000, 2_000, 80])
        XCTAssertEqual(core.asked.first?["moved"] as? Int, 2)
        XCTAssertEqual((core.asked.first?["names"] as? [[String: Any]])?.first?["name"] as? String, "Am")
        XCTAssertNil(core.asked.first?["home"])
    }

    func testOneHintIsOpenAtATimeAndStaysWithThePanelClosedUntilTheSegmentChanges() async throws {
        let (hints, notes) = try made()
        hints.look(.init(stretch: 0..<3_000))
        hints.show(true)
        await until { hints.answer != nil }
        hints.toggle(.region)
        hints.toggle(.bass)
        XCTAssertEqual(hints.open, .bass)
        hints.toggle(bass: 1_000)
        hints.show(false)
        hints.look(.init(stretch: 0..<3_000, moved: 1))
        await until { self.core.asked.count == 2 }
        XCTAssertEqual(hints.open, .bass, "the pitch changes what it says, not that it is open")
        XCTAssertEqual(hints.place?.name, "E")

        hints.look(.init(stretch: 0..<2_000))
        XCTAssertNil(hints.open)
        XCTAssertNil(hints.bass)
        XCTAssertNil(hints.answer)
        XCTAssertNotEqual(notes.state, .hearing, "with no hint wanted the hearing is let go")
        XCTAssertEqual(core.asked.count, 2)
    }

    func testTheHomeChosenIsRememberedForItsSegment() async throws {
        let (hints, _) = try made()
        hints.look(.init(stretch: 0..<3_000))
        hints.show(true)
        await until { hints.answer != nil }
        hints.choose(home: 4)
        await until { self.core.asked.count == 2 }
        XCTAssertEqual(core.asked.last?["home"] as? Int, 4)
        hints.look(.init(stretch: 0..<2_000))
        await until { self.core.asked.count == 3 }
        XCTAssertNil(core.asked.last?["home"])
        hints.look(.init(stretch: 0..<3_000))
        await until { self.core.asked.count == 4 }
        XCTAssertEqual(core.asked.last?["home"] as? Int, 4)
        hints.choose(home: 4)
        await until { self.core.asked.count == 5 }
        XCTAssertNil(core.asked.last?["home"], "the same again takes it back")
    }

    func testAHintThatIsNoMoreCloses() async throws {
        let (hints, _) = try made()
        hints.look(.init(stretch: 0..<3_000))
        hints.show(true)
        await until { hints.answer != nil }
        hints.toggle(.home)
        core.answer = nil
        hints.look(.init(stretch: 0..<3_000, moved: 1))
        await until { hints.wait == .failed }
        XCTAssertNil(hints.open)
    }

    func testWhatEachHintMarksOnTheKeys() throws {
        let region = try XCTUnwrap(RecordingKeyMarks(.region, of: Self.answer))
        XCTAssertEqual(region.region, 36...84)
        XCTAssertEqual(region.keys.sorted(), [36, 84], "the keyboard grows to hold it")
        XCTAssertFalse(region.lights(60))

        let first = try XCTUnwrap(RecordingKeyMarks(.first, of: Self.answer))
        XCTAssertEqual(first.first, [57, 60])
        XCTAssertTrue(first.lights(57))

        let home = try XCTUnwrap(RecordingKeyMarks(.home, of: Self.answer))
        XCTAssertEqual(home.home, 9)
        XCTAssertTrue(home.lights(36) && home.lights(96), "in every octave")
        XCTAssertFalse(home.lights(37))
        XCTAssertEqual(home.homes(in: .least), [45, 57, 69])

        XCTAssertEqual(RecordingKeyMarks(.bass, of: Self.answer)?.lit, [45, 40])
        XCTAssertEqual(RecordingKeyMarks(.bass, of: Self.answer, chord: Self.bass.places[1])?.lit, [40, 56])
        XCTAssertNil(RecordingKeyMarks(.bass, of: RecordingHintsAnswer(names: [], region: nil, first: nil, home: nil, bass: nil)))
    }

    func testABassTooNearTheOneBeforeHasNoTag() {
        XCTAssertEqual(PolkaRecordingBassTags.places([10, 30, 60, 290], width: 300), [10..<60, nil, 60..<256, 256..<300])
    }
}
