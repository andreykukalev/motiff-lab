import XCTest

@testable import MotiffLab

/// A note in words begun without the stylus (#1136; canvas ST-13, B-06) on the kit's piece: «Заметка» of the pencil's capsule, over the
/// place the musician chose or the bar with the cursor.
@MainActor
final class PolkaNoteEntryTests: XCTestCase {
    private var kit: OpenedKitSession?

    override func tearDown() async throws {
        kit?.close()
        kit = nil
        try await super.tearDown()
    }

    private func opened() async throws -> PolkaPieceSession {
        let kit = try await OpenedKitSession.open()
        self.kit = kit
        return kit.session
    }

    func testTheCapsulesNoteIsOverTheChosenPlace() async throws {
        let session = try await opened(), units = try XCTUnwrap(kit?.units), second = PhrasePlace(unit: units[1])
        session.phrases.choose(second)
        await until { session.score.selectionModel.chosen != nil }
        PolkaPencil(session).note()
        XCTAssertEqual(session.score.marksModel.desk.draft?.span, second.span)
        XCTAssertNotNil(session.score.selectionModel.chosen, "the place stays")
    }

    func testWithNoPlaceItIsOverTheBarWithTheCursor() async throws {
        let session = try await opened()
        XCTAssertNil(session.score.selectionModel.chosen)
        let bar = try XCTUnwrap(session.player.barNumber(at: session.player.tick))
        PolkaPencil(session).note()
        let draft = try XCTUnwrap(session.score.marksModel.desk.draft)
        XCTAssertEqual(draft.span, session.player.barBeats.span(bars: bar...bar))
        session.score.marksModel.desk.close()
        await session.score.marksModel.desk.keepLast()
        XCTAssertEqual(session.score.marksModel.marks.notes, [], "with no words there is none")
    }

    func testInAnotherKeyNoNoteIsBegun() async throws {
        let session = try await opened()
        XCTAssertTrue(session.score.keyModel.choose(3))
        PolkaPencil(session).note()
        XCTAssertNil(session.score.marksModel.desk.draft)
        XCTAssertTrue(session.score.keyModel.choose(0), "«Как написано»")
        PolkaPencil(session).note()
        XCTAssertNotNil(session.score.marksModel.desk.draft)
    }
}
