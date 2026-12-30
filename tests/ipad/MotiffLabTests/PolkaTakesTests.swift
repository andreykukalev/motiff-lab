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
