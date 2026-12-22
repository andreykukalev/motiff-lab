import XCTest

@testable import MotiffLab

/// The shelf's «Добавить такт N» and «Такт до места» on «Полка» (17.12, kit «Курсор звука, место и что звучит», canvas
/// C-04, C-05; brief 4.3.13, 4.4.3; PolkaPiecePlaying): one bar more at the place's end, refused at the piece's end and at
/// the longest place, told with «Убрать такт N»; what sounds is the place with the bar before it, the place unchanged.
@MainActor
final class PolkaPieceJoinTests: XCTestCase {
    private func session(at place: ScoreSelection) -> PolkaPieceSession {
        let session = PolkaPieceSession(piece: OpenPiece(id: 9_000_779, title: "None", pages: [], timemap: ""))
        session.score.selectionModel.answered(place)
        return session
    }

    /// Bars of three quarters from `first` to `last`, a beat every 480 ticks, the first bar at 0.
    private func threeFour(_ first: Int, _ last: Int) -> BarBeats {
        BarBeats(marks: (first...last).flatMap { bar in
            (1...3).map { beat in BarBeats.Mark(at: Double((bar - first) * 1_440 + (beat - 1) * 480), place: BarBeat(bar: bar, beat: beat)) }
        })
    }

    func testABarIsAddedOneAtATime() {
        XCTAssertEqual(PolkaPieceSession.growth(of: 5...8, lastBar: 100), .adds(9))
        XCTAssertEqual(PolkaPieceSession.growth(of: 9...9, lastBar: 100), .adds(10))
        XCTAssertEqual(PolkaPieceSession.growth(of: 0...3, lastBar: 100), .adds(4), "from a pickup")
    }

    /// E-addbar-1: at the piece's last bar there is none to add, and the item says why.
    func testNoBarIsAddedAtThePiecesEnd() {
        XCTAssertEqual(PolkaPieceSession.growth(of: 97...100, lastBar: 100), .atEnd)
        XCTAssertEqual(PolkaPieceSession.growth(of: 1...1, lastBar: 1), .atEnd, "a piece of one bar")
    }

    /// E-addbar-2: a place holds at most as many bars as music-core keeps in one (32); the item says so before asking.
    func testNoBarIsAddedToTheLongestPlace() {
        XCTAssertEqual(PolkaPieceSession.growth(of: 1...ScoreSelection.mostBars, lastBar: 100), .longest)
        XCTAssertEqual(PolkaPieceSession.growth(of: 1...(ScoreSelection.mostBars - 1), lastBar: 100), .adds(ScoreSelection.mostBars))
        XCTAssertEqual(PolkaPieceSession.growth(of: 69...100, lastBar: 100), .atEnd, "the piece's end is said first")
    }

    func testTheAddedBarIsToldWithTheWayToTakeItBack() {
        let before = ScoreSelection(onset: 1_920, end: 2_400, firstBar: 5, lastBar: 5)
        let session = session(at: ScoreSelection(onset: 1_920, end: 2_880, firstBar: 5, lastBar: 6))
        session.tellAdded(6, to: before)
        XCTAssertEqual(session.notice?.text, session.text.format("polkaPiece.added", "6."), "C-05: the bar in numerals")
        XCTAssertEqual(session.notice?.detail, session.text.format("polkaPiece.newPlace", "5–6"))
        XCTAssertEqual(session.notice?.spoken, session.placeWords.added(6, from: 5).spoken, "VoiceOver's words (BarCaptionsTests)")
        XCTAssertEqual(session.notice?.bringsBack, true)
        XCTAssertEqual(session.notice?.backTitle, session.text.format("polkaPiece.removeBar", "6."), "«Убрать 6.», not «Вернуть прежнее»")
        XCTAssertNil(session.notice?.cursor, "the cursor stayed where it was: nothing to put back")
    }

    func testARefusedBarTellsNothing() {
        let place = ScoreSelection(onset: 1_920, end: 2_400, firstBar: 5, lastBar: 5)
        let session = session(at: place)
        session.tellAdded(6, to: place)
        XCTAssertNil(session.notice)
    }

    func testAnotherPlaceChosenMeanwhileIsNoBarAdded() {
        let session = session(at: ScoreSelection(onset: 4_800, end: 5_280, firstBar: 11, lastBar: 12))
        session.tellAdded(6, to: ScoreSelection(onset: 1_920, end: 2_400, firstBar: 5, lastBar: 5))
        XCTAssertNil(session.notice)
    }

    /// «Такт до места»: what sounds starts at the bar before the place and ends with it; the place is not changed.
    func testTheLeadBarSoundsTheBarBeforeThePlace() {
        let beats = threeFour(1, 8)
        let place = 4_320.0..<5_760.0 // bar 4
        XCTAssertEqual(PolkaPieceSession.sounding(place, firstBar: 4, lead: true, beats: beats), 2_880..<5_760)
        XCTAssertEqual(PolkaPieceSession.sounding(place, firstBar: 4, lead: false, beats: beats), place, "off: the place alone")
        XCTAssertNil(PolkaPieceSession.sounding(nil, firstBar: nil, lead: true, beats: beats), "no place, nothing sounds round")
    }

    /// A place that starts inside its bar sounds from the start of the bar before the one it starts in.
    func testAPlaceStartingInsideItsBarLeadsFromTheWholeBarBefore() {
        XCTAssertEqual(PolkaPieceSession.sounding(4_800..<5_760, firstBar: 4, lead: true, beats: threeFour(1, 8)), 2_880..<5_760)
    }

    /// E-leadbar-1: no bar before the piece's first bar, so the switch says why and the place sounds alone; a pickup is
    /// a bar before bar 1, which then sounds from it.
    func testTheFirstBarHasNoLeadBar() {
        let beats = threeFour(1, 8)
        XCTAssertNil(PolkaPieceSession.leadBar(before: 1, in: beats))
        XCTAssertEqual(PolkaPieceSession.sounding(0..<1_440, firstBar: 1, lead: true, beats: beats), 0..<1_440)
        XCTAssertEqual(PolkaPieceSession.leadBar(before: 2, in: beats), 1)
        let pickup = threeFour(0, 8)
        XCTAssertNil(PolkaPieceSession.leadBar(before: 0, in: pickup), "a place from the pickup")
        XCTAssertEqual(PolkaPieceSession.leadBar(before: 1, in: pickup), 0, "bar 1 after a pickup")
        XCTAssertNil(PolkaPieceSession.leadBar(before: 5, in: BarBeats()), "before the beats are read")
    }
}
