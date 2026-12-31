import XCTest
@testable import MotiffLab

/// Listening by one sound on the recording's screen (#1453; tests 51 to 53; canvas ZV-13, ZV-15, ZV-35, ZV-39).
@MainActor
final class PolkaRecordingSoundsTests: RecordingSessionTestCase {
    /// Hears the notes it was given, as one window.
    private struct Engine: RecordingNotesSource {
        let engine = "sounds test"
        let starts: [(at: Int, velocity: Int)]

        func prepare() {}
        func rest() {}
        func hear(_ window: Range<Int>, of url: URL) async throws -> [HeardSpan] {
            starts.map { HeardSpan(note: HeardNote(key: 60, start: $0.at, end: $0.at + 50, velocity: $0.velocity), begins: true, ends: true) }
        }
    }

    /// A session of a 4-second recording whose sounds start where told, the wave laid out 10 seconds to a row.
    private func heard(_ starts: [(at: Int, velocity: Int)]) async throws -> PolkaRecordingSession {
        let session = try await ready()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("sounds-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let project = try XCTUnwrap(session.piece.own?.id), original = try XCTUnwrap(session.original)
        let url = try XCTUnwrap(OriginalSounds.file(project: project, original: original))
        lay(session, closer: 1)
        let notes = RecordingNotes(url, milliseconds: session.player.length, source: Engine(starts: starts), kept: folder)
        session.sounds.take(notes)
        await until { notes.state == .heard && (starts.isEmpty || session.sounds.shown != .none) }
        return session
    }

    private func lay(_ session: PolkaRecordingSession, closer: Double) {
        session.sheet.laid(RecordingWaveLayout(length: session.player.length, across: 1_194, height: 600, closer: closer), cursor: session.player.heard)
    }

    private let three = [(at: 500, velocity: 90), (at: 1_500, velocity: 80), (at: 2_500, velocity: 80)]

    func testThePlateOpensOnTheSoundUnderTheCursorAndTheArrowsGoByTheDots() async throws {
        let session = try await heard(three)
        defer { session.disappeared() }
        session.player.hold(segment: RecordingSegment(start: 400, end: 1_800))
        session.place(at: 700)
        session.sounds.show()
        XCTAssertEqual(session.sounds.chosen, 500..<1_500)
        XCTAssertTrue(session.sounds.again)
        XCTAssertEqual(session.player.state, .playing)
        XCTAssertEqual(session.player.heard, 500, "the cursor at the sound's start")
        XCTAssertNil(session.sounds.neighbour(later: false))
        session.sounds.step(later: true)
        session.turn(later: true)
        XCTAssertEqual(session.sounds.chosen, 2_500..<4_000, "past the segment, by the pedal too")
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 400, end: 1_800), "which stays")
        XCTAssertEqual(session.player.heard, 2_500)
        session.sounds.step(later: true)
        XCTAssertEqual(session.sounds.chosen, 2_500..<4_000)
        session.sounds.close()
        XCTAssertFalse(session.sounds.open)
        XCTAssertEqual(session.player.state, .stopped)
        XCTAssertEqual(session.player.heard, 2_500, "the cursor stays")
    }

    func testATouchOfAHumpIsHeardAtOnceAndPlayStopsAndGoesOn() async throws {
        let session = try await heard(three)
        defer { session.disappeared() }
        session.sounds.show()
        session.touch(at: 1_900)
        XCTAssertEqual(session.sounds.chosen, 1_500..<2_500)
        session.play()
        XCTAssertEqual(session.player.state, .stopped)
        XCTAssertEqual(session.sounds.chosen, 1_500..<2_500, "the sound stays chosen")
        session.play()
        XCTAssertEqual(session.player.state, .playing)
        session.sounds.toggleAgain()
        XCTAssertFalse(session.sounds.again)
        session.sounds.step(later: false)
        XCTAssertEqual(session.sounds.chosen, 500..<1_500)
        XCTAssertFalse(session.sounds.again, "moving on changes nothing of it")
        session.touch(at: 100)
        XCTAssertFalse(session.sounds.open, "no sound there")
        XCTAssertEqual(session.player.heard, 100)
    }

    /// The wave closer and farther: the sound chosen is the hump its start is in.
    func testFartherAWeakSoundIsTheHumpItWentInto() async throws {
        let session = try await heard([(at: 1_000, velocity: 90), (at: 1_150, velocity: 40), (at: 2_500, velocity: 80)])
        defer { session.disappeared() }
        XCTAssertEqual(session.sounds.shown.all, [1_000..<2_500, 2_500..<4_000])
        lay(session, closer: 4)
        XCTAssertEqual(session.sounds.shown.all.count, 3)
        session.place(at: 1_200)
        session.sounds.show()
        XCTAssertEqual(session.sounds.chosen, 1_150..<2_500)
        lay(session, closer: 1)
        XCTAssertEqual(session.sounds.chosen, 1_000..<2_500)
        XCTAssertEqual(session.player.heard, 1_000)
        XCTAssertEqual(session.player.state, .playing)
        lay(session, closer: 4)
        XCTAssertEqual(session.sounds.chosen, 1_150..<2_500, "itself again")
    }

    func testAnotherPlaceClosesThePlate() async throws {
        let session = try await heard(three)
        defer { session.disappeared() }
        session.player.hold(segment: RecordingSegment(start: 400, end: 1_800))
        session.sounds.show()
        session.beginDraw(.cursor, at: 1_600)
        session.draw(to: 1_610, moved: 2)
        XCTAssertTrue(session.sounds.open, "a finger that slipped")
        session.endDraw()
        XCTAssertEqual(session.sounds.chosen, 1_500..<2_500, "touches the sound")
        session.beginDraw(at: 3_000)
        session.draw(to: 3_900, moved: 100)
        session.endDraw()
        XCTAssertFalse(session.sounds.open)
        XCTAssertEqual(session.player.state, .stopped, "listening by one sound was not the playing to go on with")
        session.sounds.show()
        session.clearSegment()
        XCTAssertFalse(session.sounds.open)
    }

    /// The drag closes the plate, and the wave stays under the finger until it lifts.
    func testTheWaveDoesNotMoveUnderTheFingerThatClosesThePlate() async throws {
        let session = try await heard(three)
        defer { session.disappeared() }
        session.sounds.show()
        XCTAssertTrue(session.plateHolds)
        let open = RecordingWaveLayout(length: session.player.length, across: 1_194, height: 600, closer: 1, foot: 92)
        session.sheet.laid(open, cursor: session.player.heard)
        session.beginDraw(at: 1_000)
        session.draw(to: 2_000, moved: 100)
        XCTAssertFalse(session.sounds.open)
        XCTAssertTrue(session.plateHolds)
        session.endDraw()
        XCTAssertFalse(session.plateHolds)
    }

    func testCycleShowsOffMeanwhileAndAPressTurnsItOn() async throws {
        let session = try await heard(three)
        defer { session.disappeared() }
        XCTAssertTrue(session.player.cycle)
        session.sounds.show()
        session.toggleCycle()
        XCTAssertFalse(session.sounds.open)
        XCTAssertTrue(session.player.cycle)
        session.toggleCycle()
        session.sounds.show()
        session.toggleCycle()
        XCTAssertTrue(session.player.cycle)
    }

    func testAnEdgeLedNearASoundStandsAtItsStart() async throws {
        let session = try await heard(three)
        defer { session.disappeared() }
        let reach = session.sheet.layout.rows.stretch(of: 14)
        session.beginDraw(at: 500 + reach / 2)
        session.draw(to: 2_500 - reach / 2, moved: 100)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 500, end: 2_500))
        session.draw(to: 2_500 - 2 * reach, moved: 100)
        XCTAssertEqual(session.player.segment?.end, 2_500 - 2 * reach)
        session.endDraw()
        session.edges.lead(.end, to: try XCTUnwrap(session.sounds.start(beside: 2_000, later: false)))
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 500, end: 1_500), "without a finger (behavior.ru.md)")
    }

    func testALongPedalHasNoSounds() async throws {
        let session = try await heard([])
        defer { session.disappeared() }
        XCTAssertFalse(session.sounds.start(in: 0..<4_000))
        session.sounds.show()
        XCTAssertFalse(session.sounds.open)
    }

    func testTheHearingRestsUnderTheLibraryAndGoesOnOnlyWhenNothingKeepsIt() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        lay(session, closer: 1)
        let screen = PolkaRecordingUnderLibrary(session)
        screen.stands(.underLibrary)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("sounds-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let project = try XCTUnwrap(session.piece.own?.id), original = try XCTUnwrap(session.original)
        let url = try XCTUnwrap(OriginalSounds.file(project: project, original: original))
        let notes = RecordingNotes(url, milliseconds: session.player.length, source: Engine(starts: three), kept: folder)
        session.sounds.take(notes)
        session.leftActive()
        session.backActive()
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertTrue(notes.windows.isEmpty, "the app is back, the recording is still under the library")
        screen.stands(.shown)
        await until { !notes.windows.isEmpty }
        XCTAssertFalse(notes.windows.isEmpty)
    }

    func testTheKeyboardLeadsTheEdgesAndTheScaleAsAFingerDoes() async throws {
        let session = try await heard(three)
        defer { session.disappeared() }
        func press(_ input: String, _ modifiers: UIKeyModifierFlags) throws {
            try XCTUnwrap(PolkaRecordingKeyAction.all.first { $0.input == input && $0.modifiers == modifiers }).act(session)
        }
        session.place(at: 700)
        try press("[", .command)
        session.place(at: 1_800)
        try press("]", .command)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 700, end: 1_800))
        try press(UIKeyCommand.inputLeftArrow, .alternate)
        try press(UIKeyCommand.inputRightArrow, [.alternate, .shift])
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 500, end: 2_500), "to the sounds beside")
        try press(UIKeyCommand.inputLeftArrow, .alternate)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 400, end: 2_500), "none before: a tenth")
        let before = session.sheet.closer
        try press("+", .command)
        XCTAssertGreaterThan(session.sheet.closer, before)
        try press("-", .command)
        XCTAssertEqual(session.sheet.closer, before)
        session.sheet.laid(RecordingWaveLayout(length: 0, across: 0, height: 0, closer: 1), cursor: 0)
        try press("+", .command)
        XCTAssertEqual(session.sheet.closer, before, "a wave not laid out has no scale to go from")
        let keys = PolkaRecordingKeyAction.all.map { "\($0.modifiers.rawValue) \($0.input)" }
        XCTAssertEqual(Set(keys).count, keys.count, "a key does one thing")
    }
}
