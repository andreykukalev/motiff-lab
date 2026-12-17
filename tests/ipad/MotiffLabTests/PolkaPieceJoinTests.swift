import XCTest

@testable import MotiffLab

/// «+ дальше» on the shelf of «Полка» (canvas B-64; brief 4.3.13; PolkaPiecePlaying): the place it made is kept, so the
/// shelf shows the item chosen while it stays the place, and a notice tells it; a join that was refused tells nothing.
@MainActor
final class PolkaPieceJoinTests: XCTestCase {
    private func session(at place: ScoreSelection) -> PolkaPieceSession {
        let session = PolkaPieceSession(piece: OpenPiece(id: 9_000_779, title: "None", pages: [], timemap: ""))
        session.score.selectionModel.answered(place)
        return session
    }

    func testTheJoinedPlaceIsKeptAndTold() {
        let before = ScoreSelection(onset: 1_920, end: 2_400, firstBar: 5, lastBar: 5)
        let joined = ScoreSelection(onset: 1_920, end: 2_880, firstBar: 5, lastBar: 6)
        let session = session(at: joined)
        session.tellJoined(to: before)
        XCTAssertEqual(session.joined, joined)
        XCTAssertEqual(session.notice?.text, session.text.format("polkaPiece.joined", session.bars(5, 6), session.bars(5, 5)))
        XCTAssertEqual(session.notice?.bringsBack, false, "the place grew, none was taken away")
    }

    /// The join takes whole bars: a place that began inside its first bar grows from that bar's start.
    func testAPlaceThatBeganInsideItsBarIsJoinedByItsBars() {
        let joined = ScoreSelection(onset: 1_920, end: 2_880, firstBar: 5, lastBar: 6)
        let session = session(at: joined)
        session.tellJoined(to: ScoreSelection(onset: 2_160, end: 2_400, firstBar: 5, lastBar: 5))
        XCTAssertEqual(session.joined, joined)
        XCTAssertNotNil(session.notice)
    }

    func testTheJoinsMarkGoesWhenThePlaceChanges() {
        let before = ScoreSelection(onset: 1_920, end: 2_400, firstBar: 5, lastBar: 5)
        let joined = ScoreSelection(onset: 1_920, end: 2_880, firstBar: 5, lastBar: 6)
        let session = session(at: joined)
        session.wire()
        session.tellJoined(to: before)
        XCTAssertEqual(session.joined, joined)
        session.score.selectionModel.answered(before)
        XCTAssertNil(session.joined, "another place")
        session.score.selectionModel.answered(joined)
        XCTAssertNil(session.joined, "the same bars chosen again are no join")
    }

    func testARefusedJoinTellsNothing() {
        let place = ScoreSelection(onset: 0, end: 15_360, firstBar: 1, lastBar: 32)
        let session = session(at: place)
        session.tellJoined(to: place)
        XCTAssertNil(session.joined)
        XCTAssertNil(session.notice)
    }

    func testAnotherPlaceChosenMeanwhileIsNoJoin() {
        let session = session(at: ScoreSelection(onset: 4_800, end: 5_280, firstBar: 11, lastBar: 11))
        session.tellJoined(to: ScoreSelection(onset: 1_920, end: 2_400, firstBar: 5, lastBar: 5))
        XCTAssertNil(session.joined)
        XCTAssertNil(session.notice)
    }
}
