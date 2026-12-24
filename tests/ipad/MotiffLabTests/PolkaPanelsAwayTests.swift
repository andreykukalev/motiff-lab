import Combine
import XCTest

@testable import MotiffLab

/// The panels put away with a touch of the empty paper and brought back with the next one (kit rules, «Скрыть панели»;
/// brief 4.2.16; canvas PS-13…PS-15): when the page's `blank` counts, what stays as it was, and what brings them back.
/// What on the sheet is empty paper is tests/shared/sheet-taps.test.mjs'.
@MainActor
final class PolkaPanelsAwayTests: XCTestCase {
    private func session() -> PolkaPieceSession {
        let session = PolkaPieceSession(piece: OpenPiece(id: 9_000_790, title: "None", pages: [], timemap: ""))
        session.score.scorePage = RecordingScorePage()
        session.wire()
        return session
    }

    func testATouchOfThePaperHidesThePanelsAndTheNextBringsThemBack() {
        let session = session()
        XCTAssertFalse(session.tools.panels.away, "a piece opens with its panels")
        var told = 0
        let watching = session.objectWillChange.sink { told += 1 }
        defer { watching.cancel() }
        session.score.handle(.blank)
        XCTAssertTrue(session.tools.panels.away)
        session.score.handle(.blank)
        XCTAssertFalse(session.tools.panels.away)
        XCTAssertEqual(told, 0, "the session is not told: only the frame round the notes is drawn again")
    }

    func testThePanelsGoingLeaveTheChosenPlaceAndTheSoundAsTheyAre() {
        let session = session()
        let place = ScoreSelection(onset: 1920, end: 3840, firstBar: 2, lastBar: 2)
        session.score.selectionModel.answered(place)
        let (sound, repeated) = (session.player.state, session.player.cycle)
        session.score.handle(.blank)
        XCTAssertEqual(session.score.selectionModel.selection, place)
        XCTAssertEqual(session.player.state, sound)
        XCTAssertEqual(session.player.cycle, repeated)
    }

    func testATapInABarOfTheNotesNeverHidesThePanels() {
        let session = session()
        session.score.selectionModel.answered(ScoreSelection(onset: 1920, end: 3840, firstBar: 2, lastBar: 2))
        session.score.handle(.bar(start: 0, end: 1920))
        XCTAssertFalse(session.tools.panels.away)
    }

    /// Test 13: a tool of the pencil has the sheet to itself, so a touch of the margin puts nothing away.
    func testWithAToolOfThePencilOnThePaperDoesNothing() {
        let session = session()
        session.score.phraseSigns.tool = true
        session.score.handle(.blank)
        XCTAssertFalse(session.tools.panels.away, "the boundary's tool")
        session.score.phraseSigns.tool = false
        session.score.fingering.model.take(.tool)
        session.score.handle(.blank)
        XCTAssertFalse(session.tools.panels.away, "the fingers'")
        session.score.fingering.model.take(nil)
        session.score.handle(.blank)
        XCTAssertTrue(session.tools.panels.away)
    }

    func testARecordingOverTheNotesBringsThePanelsBack() {
        let session = session()
        session.score.handle(.blank)
        session.coverNotes(true)
        XCTAssertFalse(session.tools.panels.away)
    }

    /// In «Крупно» the bars are its own: the panels are back as it opens, and the paper puts nothing away.
    func testLargeOpensWithItsBarsAndKeepsThem() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let session = kit.session
        session.score.shown = true
        let second = PhrasePlace(unit: kit.units[1])
        session.phrases.choose(second)
        for _ in 0..<50 where session.player.selection != second.span { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(session.player.selection, second.span, "a place to show large")
        session.score.handle(.blank)
        XCTAssertTrue(session.tools.panels.away)
        session.tools.rhythm.enter(.notes)
        for _ in 0..<50 where !session.tools.rhythm.open { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(session.tools.rhythm.open)
        XCTAssertFalse(session.tools.panels.away, "back as it opens")
        session.score.handle(.blank)
        XCTAssertFalse(session.tools.panels.away)
    }

    func testOnlyWhatOpensBringsThePanelsBack() {
        XCTAssertTrue(PolkaPanelsFollow.opened([false, false], [false, true]))
        XCTAssertTrue(PolkaPanelsFollow.opened([true, false], [false, true]), "one closed as another opened")
        XCTAssertFalse(PolkaPanelsFollow.opened([true, false], [false, false]), "a panel closed")
        XCTAssertFalse(PolkaPanelsFollow.opened([true, true], [true, true]))
    }
}
