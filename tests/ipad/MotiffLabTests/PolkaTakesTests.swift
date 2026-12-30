import XCTest

@testable import MotiffLab

/// «Записать себя» from the plaque (instruction of 30 December, part 10, «Записать себя»; its acceptance 5 and 6): pause, go on and stop give one take; the
/// plaque then offers it, and its × leaves it in the list; a take deleted comes back with «Вернуть».
@MainActor
final class PolkaTakesTests: XCTestCase {
    private var root: URL!
    private var takes: PolkaTakes!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("PolkaTakesTests-\(UUID().uuidString)", isDirectory: true)
        WalkMicrophone.asked = PretendedMicrophone()
        takes = PolkaTakes(store: TakesStore(root: root))
        takes.wire(pdf: OpenPiece(id: 9_000_834, title: "None", pages: [], timemap: "", file: root.appendingPathComponent("none.motifflab")), page: { 4 })
    }

    override func tearDown() async throws {
        WalkMicrophone.asked = nil
        try? FileManager.default.removeItem(at: root)
    }

    private func record() async {
        takes.toggleRecording()
        await until { self.takes.recording }
        XCTAssertTrue(takes.recording)
    }

    func testPauseGoOnAndStopFromThePlaqueGiveOneTake() async throws {
        await record()
        takes.togglePause()
        XCTAssertTrue(takes.paused)
        takes.togglePause()
        XCTAssertFalse(takes.paused)
        takes.stopOnPlaque()
        XCTAssertEqual(takes.made?.take.number, 1, "offered at once")
        await until { self.takes.made?.kept == true }
        XCTAssertEqual(takes.takes.count, 1)
        XCTAssertEqual(takes.takes.first, takes.made?.take)
        XCTAssertEqual(takes.takes.first?.page, 4, "of the page that was open")
        takes.closeMade()
        XCTAssertNil(takes.made)
        XCTAssertEqual(takes.takes.count, 1, "only the plaque goes")
    }

    func testTheCardsStopOffersNothing() async {
        await record()
        takes.toggleRecording()
        await until { !self.takes.takes.isEmpty }
        XCTAssertEqual(takes.takes.count, 1)
        XCTAssertNil(takes.made, "it is in the list there")
    }

    /// «Ещё раз» records another where the one offered began, under the next number.
    func testAgainRecordsAnotherTake() async {
        await record()
        takes.stopOnPlaque()
        await until { self.takes.made?.kept == true }
        takes.again()
        await until { self.takes.recording }
        XCTAssertNil(takes.made)
        takes.stopOnPlaque()
        await until { self.takes.made?.kept == true }
        XCTAssertEqual(takes.takes.map(\.number), [2, 1])
    }

    /// The notes that come in with the take move the cursor: the take begins where they do.
    func testATakeBeginsWhereItsNotesDo() async {
        TakeSwitch.withSound.on = true
        defer { TakeSwitch.withSound.on = false }
        var cursor = 960
        takes.open = { PolkaTakes.Spot(span: cursor..<cursor) }
        takes.playNotes = { _ in cursor += 60 }
        // Counted, the notes come in a moment before the take is seen to be on.
        let timeline = PlaybackTimeline(tempos: [.init(at: 0, microsecondsPerQuarter: 250_000)], beats: [],
                                        bars: [0, 960].map { .init(start: $0, beatTicks: 480, beatsPerBar: 2, origin: $0, countTicks: 480) }, end: 1920)
        takes.count = { timeline.count(to: $0, rate: 1, beatsPerMinute: $1) }
        await record()
        takes.toggleRecording()
        await until { !self.takes.takes.isEmpty }
        XCTAssertEqual(takes.takes.first?.onset, 960)
    }

    /// The number of a take deleted is given to no other while it can come back.
    func testANumberIsGivenOnce() async throws {
        await record()
        takes.toggleRecording()
        await until { !self.takes.takes.isEmpty }
        try takes.remove(XCTUnwrap(takes.takes.first))
        await until { self.takes.takes.isEmpty }
        await record()
        takes.toggleRecording()
        await until { !self.takes.takes.isEmpty }
        XCTAssertEqual(takes.takes.first?.number, 2)
    }

    /// What goes wrong while the card is not in view is told at once.
    func testAFailureIsToldWhileTheCardIsNotInView() async throws {
        await record()
        takes.toggleRecording()
        await until { !self.takes.takes.isEmpty }
        let take = try XCTUnwrap(takes.takes.first), told = PolkaTold()
        try Data([1]).write(to: XCTUnwrap(takes.list.sound(of: take)))
        let following = PolkaAwayTold.takes(takes, told, text: UIText(language: "ru"))
        takes.listed = true
        takes.play(take)
        await until { self.takes.problem != nil }
        XCTAssertNil(told.notice, "the card shows it")
        takes.listed = false
        takes.closeProblem()
        takes.play(take)
        await until { told.notice != nil }
        XCTAssertEqual(told.notice?.text, PolkaTakes.Problem.unreadable.said(UIText(language: "ru")))
        following.cancel()
    }

    func testADeletedTakeIsToldAndPutBack() async throws {
        await record()
        takes.stopOnPlaque()
        await until { self.takes.made?.kept == true }
        let take = try XCTUnwrap(takes.takes.first)
        var told: Take?
        takes.tell = { told = $0 }
        takes.remove(take)
        XCTAssertEqual(told, take)
        XCTAssertNil(takes.made, "the plaque offers no take that is gone")
        await until { self.takes.takes.isEmpty }
        takes.putBack()
        await until { !self.takes.takes.isEmpty }
        XCTAssertEqual(takes.takes, [take])
    }
}
