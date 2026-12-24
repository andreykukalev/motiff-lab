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

    /// The place of the whole bars `first` to `last` of `beats`.
    private func place(_ first: Int, _ last: Int, in beats: BarBeats) throws -> ScoreSelection {
        let span = try XCTUnwrap(beats.span(bars: first...last))
        return ScoreSelection(onset: span.lowerBound, end: span.upperBound, firstBar: first, lastBar: last)
    }

    func off_testABarIsAddedOneAtATime() throws {
        let beats = threeFour(1, 100), pickup = threeFour(0, 100)
        XCTAssertEqual(PolkaPieceSession.growth(of: try place(5, 8, in: beats), beats: beats), .adds(9))
        XCTAssertEqual(PolkaPieceSession.growth(of: try place(9, 9, in: beats), beats: beats), .adds(10))
        XCTAssertEqual(PolkaPieceSession.growth(of: try place(0, 3, in: pickup), beats: pickup), .adds(4), "from a pickup")
        XCTAssertNil(PolkaPieceSession.growth(of: try place(5, 8, in: beats), beats: BarBeats()), "before the beats are read")
    }

    /// Andrei, 23.12 (PS-04): «+1 после места» from «0.3–4.2» gives «0.3–5»: only the end moves, to the end of the next
    /// bar; a place that starts inside a bar keeps its start.
    func off_testTheAddedBarMovesOnlyTheEndToTheEndOfTheNextBar() {
        let beats = elise(bars: 23)
        let phrase = ScoreSelection(onset: 0, end: 2_880, firstBar: 0, lastBar: 4)
        XCTAssertEqual(phrase.address(in: beats).text, "0.3–4.2")
        XCTAssertEqual(PolkaPieceSession.growth(of: phrase, beats: beats), .adds(5))
        let grown = PolkaPieceSession.grown(phrase, by: 5, beats: beats)
        XCTAssertEqual(grown, 0..<3_840)
        XCTAssertEqual(beats.address(of: grown)?.text, "0.3–5")
        let second = ScoreSelection(onset: 2_880, end: 6_000, firstBar: 4, lastBar: 8)
        XCTAssertEqual(beats.address(of: PolkaPieceSession.grown(second, by: 9, beats: beats))?.text, "4.3–9", "the start stays inside its bar")
    }

    /// E-addbar-5: a place that ends inside the piece's last bar goes to its end; there is no bar after it.
    func off_testAPlaceInsideTheLastBarGoesToThePiecesEnd() {
        let beats = elise(bars: 23)
        let place = ScoreSelection(onset: 13_680, end: 16_320, firstBar: 19, lastBar: 23)
        XCTAssertEqual(place.address(in: beats).text, "19.3–23.1")
        XCTAssertEqual(PolkaPieceSession.growth(of: place, beats: beats), .adds(23))
        XCTAssertEqual(PolkaPieceSession.grown(place, by: 23, beats: beats), 13_680..<16_800)
    }

    /// E-edge-4: the buttons of the handles go by bars; the edge that is not moved stays inside its bar.
    func off_testAHandlesButtonMovesItsEdgeByABar() {
        let beats = elise(bars: 23)
        let phrase = ScoreSelection(onset: 2_880, end: 7_200, firstBar: 4, lastBar: 10)
        func moved(start: Bool, by: Int) -> String? {
            PolkaPieceSession.moved(phrase, start: start, by: by, beats: beats).flatMap { beats.address(of: $0)?.text }
        }
        XCTAssertEqual(phrase.address(in: beats).text, "4.3–10.2")
        XCTAssertEqual(moved(start: true, by: 1), "5–10.2")
        XCTAssertEqual(moved(start: true, by: -1), "3–10.2")
        XCTAssertEqual(moved(start: false, by: 1), "4.3–11")
        XCTAssertEqual(moved(start: false, by: -1), "4.3–9")
        XCTAssertNil(moved(start: true, by: 7), "never past the other edge")
        XCTAssertNil(moved(start: false, by: 20), "the piece has no such bar")
    }

    /// E-edge-4: in the piece's first and last bars the edge goes out to the piece's own start and end, and no further.
    func off_testAHandlesButtonReachesThePiecesStartAndEnd() {
        let beats = threeFour(1, 4)
        func moved(_ from: Double, _ to: Double, start: Bool) -> String? {
            let place = ScoreSelection(onset: from, end: to, firstBar: 1, lastBar: 4)
            return PolkaPieceSession.moved(place, start: start, by: start ? -1 : 1, beats: beats).flatMap { beats.address(of: $0)?.text }
        }
        XCTAssertEqual(moved(480, 4_800, start: true), "1–4.1")
        XCTAssertEqual(moved(480, 4_800, start: false), "1.2–4")
        XCTAssertNil(moved(0, 5_760, start: true))
        XCTAssertNil(moved(0, 5_760, start: false))
    }

    /// «К Элизе»: an eighth before `bars` bars of 3/8.
    private func elise(bars: Int) -> BarBeats {
        BarBeats(marks: [BarBeats.Mark(at: 0, place: BarBeat(bar: 0, beat: 3))] + (0..<bars * 3).map {
            BarBeats.Mark(at: Double(($0 + 1) * 240), place: BarBeat(bar: $0 / 3 + 1, beat: $0 % 3 + 1))
        })
    }

    /// E-addbar-1: at the piece's last bar there is none to add, and the item says why.
    func off_testNoBarIsAddedAtThePiecesEnd() throws {
        let beats = threeFour(1, 100), short = threeFour(1, 1)
        XCTAssertEqual(PolkaPieceSession.growth(of: try place(97, 100, in: beats), beats: beats), .atEnd)
        XCTAssertEqual(PolkaPieceSession.growth(of: try place(1, 1, in: short), beats: short), .atEnd, "a piece of one bar")
    }

    /// E-addbar-2: a place holds at most as many bars as music-core keeps in one (32); the item says so before asking.
    func off_testNoBarIsAddedToTheLongestPlace() throws {
        let beats = threeFour(1, 100), most = ScoreSelection.mostBars
        XCTAssertEqual(PolkaPieceSession.growth(of: try place(1, most, in: beats), beats: beats), .longest)
        XCTAssertEqual(PolkaPieceSession.growth(of: try place(1, most - 1, in: beats), beats: beats), .adds(most))
        XCTAssertEqual(PolkaPieceSession.growth(of: try place(69, 100, in: beats), beats: beats), .atEnd, "the piece's end is said first")
    }

    func off_testTheAddedBarIsToldWithTheWayToTakeItBack() {
        let before = ScoreSelection(onset: 1_920, end: 2_400, firstBar: 5, lastBar: 5)
        let session = session(at: ScoreSelection(onset: 1_920, end: 2_880, firstBar: 5, lastBar: 6))
        session.tellAdded(6, to: before)
        XCTAssertEqual(session.notice?.text, session.text.format("polkaPiece.added", "6."), "C-05: the bar in numerals")
        XCTAssertEqual(session.notice?.detail, session.text.format("polkaPiece.newPlace", "5–6"))
        XCTAssertEqual(session.notice?.spoken, session.placeWords.added(6, place: BarSpan(5, 6)).spoken, "VoiceOver's words (BarCaptionsTests)")
        XCTAssertEqual(session.notice?.bringsBack, true)
        XCTAssertEqual(session.notice?.backTitle, session.text.format("polkaPiece.removeBar", "6."), "«Убрать 6.», not «Вернуть прежнее»")
        XCTAssertNil(session.notice?.cursor, "the cursor stayed where it was: nothing to put back")
    }

    func off_testARefusedBarTellsNothing() {
        let place = ScoreSelection(onset: 1_920, end: 2_400, firstBar: 5, lastBar: 5)
        let session = session(at: place)
        session.tellAdded(6, to: place)
        XCTAssertNil(session.notice)
    }

    func off_testAnotherPlaceChosenMeanwhileIsNoBarAdded() {
        let session = session(at: ScoreSelection(onset: 4_800, end: 5_280, firstBar: 11, lastBar: 12))
        session.tellAdded(6, to: ScoreSelection(onset: 1_920, end: 2_400, firstBar: 5, lastBar: 5))
        XCTAssertNil(session.notice)
    }

    /// «Такт до места»: what sounds starts at the bar before the place and ends with it; the place is not changed.
    func off_testTheLeadBarSoundsTheBarBeforeThePlace() {
        let beats = threeFour(1, 8)
        let place = 4_320.0..<5_760.0 // bar 4
        XCTAssertEqual(PolkaPieceSession.sounding(place, firstBar: 4, lead: true, beats: beats), 2_880..<5_760)
        XCTAssertEqual(PolkaPieceSession.sounding(place, firstBar: 4, lead: false, beats: beats), place, "off: the place alone")
        XCTAssertNil(PolkaPieceSession.sounding(nil, firstBar: nil, lead: true, beats: beats), "no place, nothing sounds round")
    }

    /// A place that starts inside its bar sounds from the start of the bar before the one it starts in.
    func off_testAPlaceStartingInsideItsBarLeadsFromTheWholeBarBefore() {
        XCTAssertEqual(PolkaPieceSession.sounding(4_800..<5_760, firstBar: 4, lead: true, beats: threeFour(1, 8)), 2_880..<5_760)
    }

    /// E-leadbar-1: no bar before the piece's first bar, so the switch says why and the place sounds alone; a pickup is
    /// a bar before bar 1, which then sounds from it.
    func off_testTheFirstBarHasNoLeadBar() {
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
