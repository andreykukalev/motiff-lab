import XCTest

@testable import MotiffLab

/// The notes of a recording heard in the background and kept (1.34, #1453), with an engine that is told what to hear.
@MainActor
final class RecordingNotesTests: XCTestCase {
    /// Hears one note in the middle of each window's step, the window's number above C.
    private actor Engine: RecordingNotesSource {
        struct Broken: Error {}

        nonisolated let engine: String
        private(set) var heard: [Int] = []
        private(set) var prepared = 0
        private(set) var rested = 0
        private var failures: Int
        private let seconds: Double

        init(_ engine: String = "test 1", failures: Int = 0, seconds: Double = 0) {
            self.engine = engine
            self.failures = failures
            self.seconds = seconds
        }

        func prepare() { prepared += 1 }
        func rest() { rested += 1 }

        func hear(_ window: Range<Int>, of url: URL) async throws -> [HeardSpan] {
            if failures > 0 {
                failures -= 1
                throw Broken()
            }
            if seconds > 0 { try await Task.sleep(for: .seconds(seconds)) }
            let index = (window.lowerBound + HearingWindows.lead) / HearingWindows.step
            heard.append(index)
            return [RecordingNotesTests.span(index)]
        }
    }

    nonisolated private static func span(_ window: Int) -> HeardSpan {
        let start = window * HearingWindows.step + 6_000
        return HeardSpan(note: HeardNote(key: 60 + window, start: start, end: start + 1_000, velocity: 80), begins: true, ends: true)
    }

    private var folder: URL!
    private var sound: URL!
    /// Five windows.
    private let milliseconds = 60_000

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("recording-notes-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        sound = folder.appendingPathComponent("take.wav")
        try Data(repeating: 1, count: 100).write(to: sound)
    }

    override func tearDown() async throws {
        try FileManager.default.removeItem(at: folder)
    }

    private var kept: URL { folder.appendingPathComponent("kept", isDirectory: true) }

    private func notes(_ source: (any RecordingNotesSource)?) -> RecordingNotes {
        RecordingNotes(sound, milliseconds: milliseconds, source: source, kept: kept)
    }

    private func store(_ engine: String = "test 1") -> RecordingNotesStore {
        RecordingNotesStore(sound: sound, engine: engine, folder: kept)
    }

    func testWhatIsInViewIsHeardFirstAndTheRestAfterIt() async {
        let engine = Engine()
        let notes = notes(engine)
        XCTAssertEqual(notes.state, .resting)
        XCTAssertNil(notes.notes(in: 0..<1_000), "nothing is said of a place not heard")
        notes.look(at: 27_000..<30_000)
        XCTAssertEqual(notes.state, .hearing)
        await until { notes.state == .heard }
        XCTAssertEqual(notes.state, .heard)
        let heard = await engine.heard
        XCTAssertEqual(heard, [2, 3, 4, 1, 0])
        XCTAssertEqual(notes.notes(in: 0..<milliseconds)?.map(\.key), [60, 61, 62, 63, 64])
        XCTAssertEqual(notes.notes(in: 19_500..<20_000)?.map(\.key), [61], "a note that sounds into the stretch")
        XCTAssertEqual(notes.notes(in: 20_000..<21_000), [], "heard, and nothing sounds")
        XCTAssertEqual(notes.notes(in: 19_000..<19_000)?.map(\.key), [61], "an empty stretch is its moment")
        let rested = await engine.rested
        XCTAssertEqual(rested, 1, "the engine leaves the memory once it is done")
        XCTAssertNotNil(notes.pace.ready)
        XCTAssertNotNil(notes.pace.first)
        XCTAssertNotNil(notes.pace.fastest)
    }

    func testWhatWasHeardIsKeptAndTheEngineIsNotAskedAgain() async {
        let first = notes(Engine())
        first.look(at: 0..<1)
        await until { first.state == .heard }

        let engine = Engine()
        let again = notes(engine)
        again.look(at: 0..<1)
        await until { again.state == .heard }
        XCTAssertEqual(again.notes(in: 0..<milliseconds), first.notes(in: 0..<milliseconds))
        let prepared = await engine.prepared
        XCTAssertEqual(prepared, 0)
        XCTAssertNil(again.pace.ready)
        XCTAssertNotNil(again.pace.fastest, "the pace is kept too")
    }

    func testLettingGoStopsAndTheNextLookGoesOn() async {
        let engine = Engine(seconds: 0.05)
        let notes = notes(engine)
        notes.look(at: 0..<1)
        await until { !notes.windows.isEmpty }
        notes.rest()
        XCTAssertEqual(notes.state, .resting)
        notes.look(at: 50_000..<51_000)
        await until { notes.state == .heard }
        XCTAssertEqual(notes.windows.count, 5)
        let heard = await engine.heard
        XCTAssertEqual(Set(heard).count, heard.count, "no window is heard twice")
        let prepared = await engine.prepared
        XCTAssertEqual(prepared, 2, "the engine was let go in between")
    }

    /// The hints' segment is heard before what the keyboard asks for, and one letting go does not stop the other.
    func testTwoAskEachForItself() async {
        let engine = Engine(seconds: 0.05)
        let notes = notes(engine)
        notes.look(at: 30_000..<31_000)
        notes.look(at: 10_000..<11_000, for: .hints)
        await until { !notes.windows.isEmpty }
        notes.rest()
        XCTAssertEqual(notes.state, .hearing)
        notes.look(at: 30_000..<31_000)
        await until { notes.windows.count > 2 }
        notes.rest(.hints)
        XCTAssertEqual(notes.state, .hearing)
        notes.rest()
        XCTAssertNotEqual(notes.state, .hearing)
        let heard = await engine.heard
        XCTAssertEqual(Array(heard.prefix(2)), [0, 2])
    }

    func testAWindowIsTriedTwice() async {
        let engine = Engine(failures: 1)
        let notes = notes(engine)
        notes.look(at: 0..<1)
        await until { notes.state == .heard }
        XCTAssertEqual(notes.state, .heard)

        let broken = Engine("test 2", failures: 2)
        let failed = self.notes(broken)
        failed.look(at: 0..<1)
        await until { failed.state == .failed }
        XCTAssertEqual(failed.state, .failed)
        failed.look(at: 0..<1)
        XCTAssertEqual(failed.state, .failed, "a scroll does not start it again")
        failed.rest()
        failed.look(at: 0..<1)
        await until { failed.state == .heard }
        XCTAssertEqual(failed.state, .heard, "a new visit does")
    }

    /// The dots ask all the while the screen is there: «Клавиши» off and on still tries again (#1453).
    func testAFailureIsTriedAgainWhileAnotherStillAsks() async {
        let notes = notes(Engine(failures: 2))
        notes.look(at: 0..<1, for: .sounds)
        notes.look(at: 0..<1, for: .keys)
        await until { notes.state == .failed }
        notes.rest(.keys)
        XCTAssertEqual(notes.state, .resting)
        notes.look(at: 0..<1, for: .keys)
        await until { notes.state == .heard }
        XCTAssertEqual(notes.state, .heard)
    }

    /// The iPad is judged by its fastest window, the kept ones too, and gives up after two.
    func testAnIPadTooSlowHearsNoFurther() async {
        let slow = RecordingNotes.patience + 1
        store().keep(.init(spans: [Self.span(0)], seconds: slow + 3), at: 0)
        store().keep(.init(spans: [Self.span(1)], seconds: slow), at: 1)
        let engine = Engine()
        let quick = notes(engine)
        quick.look(at: 0..<1)
        await until { quick.state == .heard }
        XCTAssertEqual(quick.state, .heard, "one quick window on the next visit is enough to go on")

        let other = RecordingNotes(sound, milliseconds: milliseconds, source: Engine(seconds: 0.01), kept: kept, patience: 0)
        XCTAssertEqual(other.state, .resting)
        try? FileManager.default.removeItem(at: kept)
        other.look(at: 0..<1)
        await until { other.state == .tooSlow }
        XCTAssertEqual(other.state, .tooSlow)
        XCTAssertEqual(other.windows.count, 2)
        XCTAssertNotNil(other.notes(in: 0..<milliseconds / 5), "what it heard stays")
    }

    func testWithNoEngineNothingIsHeard() {
        let notes = notes(nil)
        notes.look(at: 0..<1)
        XCTAssertEqual(notes.state, .off)
        notes.rest()
        XCTAssertEqual(notes.state, .off)
        XCTAssertNil(notes.notes(in: 0..<1))
    }

    func testTheFileKeepsWindowsAsTheyWereHeard() throws {
        XCTAssertEqual(store().windows(), [:])
        let cut = HeardSpan(note: HeardNote(key: 21, start: 0, end: 14_000, velocity: 1), begins: false, ends: false)
        let windows = [3: RecordingNotesStore.Window(spans: [Self.span(3), cut], seconds: 1.5), 0: RecordingNotesStore.Window(spans: [], seconds: 2)]
        for (index, window) in windows { store().keep(window, at: index) }
        XCTAssertEqual(store().windows(), windows)

        // The app was closed in the middle of a line: only that window is lost, also the next one written after it.
        let torn = try FileHandle(forUpdating: store().file)
        try torn.seekToEnd()
        try torn.write(contentsOf: Data(#"{"window":1,"sec"#.utf8))
        try torn.close()
        XCTAssertEqual(store().windows(), windows)
        store().keep(.init(spans: [], seconds: 1), at: 2)
        XCTAssertEqual(Set(store().windows().keys), [0, 2, 3])
    }

    func testAnotherSoundOrEngineIsHeardAnew() throws {
        store().keep(.init(spans: [Self.span(0)], seconds: 1), at: 0)
        XCTAssertEqual(store("test 2").windows(), [:], "another engine's notes are not used")
        store("test 2").keep(.init(spans: [], seconds: 1), at: 4)
        XCTAssertEqual(Set(store("test 2").windows().keys), [4])
        XCTAssertEqual(store().windows(), [:], "and are written over")

        let hearing = store("test 2")
        try Data(repeating: 2, count: 200).write(to: sound)
        XCTAssertEqual(store("test 2").windows(), [:], "another file under the same name")
        hearing.keep(.init(spans: [], seconds: 1), at: 2)
        XCTAssertEqual(store("test 2").windows(), [:], "what was heard while the sound was replaced is not the new one's")
        try FileManager.default.removeItem(at: sound)
        XCTAssertEqual(store("test 2").windows(), [:])
        store("test 2").keep(.init(spans: [], seconds: 1), at: 1)
        try Data(repeating: 2, count: 200).write(to: sound)
        XCTAssertEqual(store("test 2").windows(), [:], "nothing is kept of a sound that is not there")
    }
}
