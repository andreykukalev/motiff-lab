import XCTest

@testable import MotiffLab

/// The one cursor on the notes of «Полка» (17.12, kit «Курсор звука, место и что звучит», canvas C-03; brief 6.8.4 item
/// 6; PolkaPieceSession): the session hands the playback model how the musician changed the place, from the selection's
/// own history (SelectionModel.changed); a new place is told with «Вернуть прежнее», which brings back the place and the
/// cursor where it stood. The engine is not running here, so the cursor before every change stands at 0.
@MainActor
final class PolkaPieceCursorTests: XCTestCase {
    private let first = ScoreSelection(onset: 1_920, end: 2_400, firstBar: 5, lastBar: 5)
    private let second = ScoreSelection(onset: 4_800, end: 5_280, firstBar: 11, lastBar: 11)

    private func session(_ id: Int32) -> PolkaPieceSession {
        let session = PolkaPieceSession(piece: OpenPiece(id: id, title: "None", pages: [], timemap: ""))
        session.score.selectionModel.open(session.piece)
        session.wire()
        return session
    }

    /// The place changed by the musician as ScoreController.select does it: a step of the history, the selection, then
    /// what Play takes for it, which the session follows.
    private func choose(_ place: ScoreSelection?, in session: PolkaPieceSession, replaces: Bool = false) {
        let selection = session.score.selectionModel
        selection.record(from: selection.selection, to: place, gesture: nil, replaces: replaces)
        selection.answered(place)
        session.score.focusModel.updatePlayRange()
    }

    func testAStepOfThePlacesHistoryMovesTheCursorByItsKind() {
        XCTAssertEqual(PolkaPieceSession.placeChange(.create), .new, "a place made where there was none")
        XCTAssertEqual(PolkaPieceSession.placeChange(.replace), .new, "a place chosen in place of another")
        XCTAssertEqual(PolkaPieceSession.placeChange(.change), .edge, "an edge moved")
        XCTAssertEqual(PolkaPieceSession.placeChange(.clear), .kept)
        XCTAssertEqual(PolkaPieceSession.placeChange(nil), .kept, "the resume point, Undo, Redo")
    }

    func testTheSelectionSaysHowItChangedLast() {
        let session = session(9_000_801)
        let selection = session.score.selectionModel
        selection.record(from: nil, to: first, gesture: nil)
        XCTAssertEqual(selection.changed, .create)
        selection.record(from: first, to: second, gesture: nil, replaces: true)
        XCTAssertEqual(selection.changed, .replace)
        selection.record(from: second, to: ScoreSelection(onset: 4_800, end: 5_760, firstBar: 11, lastBar: 12), gesture: nil)
        XCTAssertEqual(selection.changed, .change)
        selection.record(from: second, to: second, gesture: "edge-1")
        XCTAssertEqual(selection.changed, .change, "a gesture that ends where its step began moved an edge at most")
    }

    func testANewPlaceTakesTheCursorToItsStartAndIsToldWithTheWayBack() {
        let session = session(9_000_802)
        choose(first, in: session)
        XCTAssertEqual(session.player.selection, 1_920..<2_400)
        XCTAssertFalse(session.player.leadIn, "the cursor is at the place's start, inside it")
        XCTAssertEqual(session.notice?.text, session.text.format("polkaPiece.newPlace.stopped", session.bars(5, 5)))
        XCTAssertEqual(session.notice?.bringsBack, true)
        XCTAssertEqual(session.notice?.cursor, 0, "the cursor where it stood, for «Вернуть прежнее»")
    }

    func testAPlaceChosenInPlaceOfAnotherIsANewPlace() {
        let session = session(9_000_803)
        choose(first, in: session)
        session.closeNotice()
        choose(second, in: session, replaces: true)
        XCTAssertEqual(session.player.selection, 4_800..<5_280)
        XCTAssertEqual(session.notice?.text, session.text.format("polkaPiece.newPlace.stopped", session.bars(11, 11)))
        XCTAssertEqual(session.notice?.bringsBack, true)
    }

    func testAnEdgeMovedIsNoNewPlace() {
        let session = session(9_000_804)
        choose(first, in: session)
        session.closeNotice()
        choose(ScoreSelection(onset: 1_920, end: 2_880, firstBar: 5, lastBar: 6), in: session)
        XCTAssertEqual(session.player.selection, 1_920..<2_880)
        XCTAssertNil(session.notice, "the place grew; the cursor stays where it is inside it")
    }

    func testBringingBackPutsThePlaceAndTheCursorBack() {
        let session = session(9_000_805)
        choose(first, in: session)
        choose(second, in: session, replaces: true)
        XCTAssertEqual(session.notice?.cursor, 0)
        session.bringBack()
        XCTAssertNil(session.notice)
        // The place before, as Undo selects it again through music-core (no step of the player's).
        session.score.selectionModel.answered(first)
        session.score.focusModel.updatePlayRange()
        XCTAssertEqual(session.player.selection, 1_920..<2_400)
        XCTAssertTrue(session.player.cycle)
        XCTAssertTrue(session.player.leadIn, "the cursor back at 0, before the place with «Повтор» on: a lead-in into it")
        XCTAssertNil(session.notice, "a place brought back is told no more")
    }

    func testAPlaceClearedIsToldWithTheWayBack() {
        let session = session(9_000_806)
        choose(first, in: session)
        session.closeNotice()
        choose(nil, in: session)
        XCTAssertNil(session.player.selection)
        XCTAssertEqual(session.notice?.text, session.text.format("polkaPiece.cleared", session.bars(5, 5)))
        XCTAssertEqual(session.notice?.bringsBack, true)
        XCTAssertNil(session.notice?.cursor, "a clear leaves the cursor where it is")
    }
}
