import Combine
import XCTest
@testable import MotiffLab

/// A finger or the Pencil moved along the recording's wave (kit rules, «Запись: отрезок, курсор, скорость», 18.12; brief
/// 4.13.10 and 7.26; canvas R-02 to R-04), as the recording's session holds it (PolkaRecordingTouch.swift): a new
/// segment drawn after a touch's slip, in either direction, with the rules of «Отсюда» and «Досюда», the one before dashed and
/// its way back; the cursor dragged with the sound following it and the playing waiting; an edge dragged with the second
/// at it going round; a gesture the system took away putting back what it changed. And the rules the wave's gesture
/// takes them by (`DragAlong`, `RecordingWaveTouch`, `RecordingScrub`, `RecordingWaveRows.edges`).
@MainActor
final class PolkaRecordingTouchTests: RecordingSessionTestCase {
    /// Far enough for a new segment.
    private let far = Double(PolkaBehavior.touchSlop)

    // MARK: - The rules

    /// The first movement decides: along the wave the finger acts, up or down it scrolls.
    func testTheFirstMovementDecidesAlongOrAcross() {
        XCTAssertTrue(DragAlong.along(CGSize(width: 12, height: 5)))
        XCTAssertTrue(DragAlong.along(CGSize(width: -12, height: 5)))
        XCTAssertFalse(DragAlong.along(CGSize(width: 5, height: 12)))
        XCTAssertFalse(DragAlong.along(CGSize(width: 10, height: -10)), "a diagonal scrolls")
    }

    /// A handle wins over the cursor; the nearer handle wins; the cursor within reach, or any place inside the segment,
    /// takes the cursor; elsewhere a new segment.
    func testAHandleWinsOverTheCursorAndInsideTheSegmentTakesTheCursor() {
        let reach = Double(PolkaSize.touchMin) / 2
        XCTAssertEqual(RecordingWaveTouch.taken(at: 100, handles: (100, 300), cursor: 105, inside: false), .edge(.start), "the handle over the cursor")
        XCTAssertEqual(RecordingWaveTouch.taken(at: 100, over: true, handles: (100, 300), cursor: 105, inside: false), .cursor, "by its knob over the bars")
        XCTAssertEqual(RecordingWaveTouch.taken(at: 300, over: true, handles: (100, 300), cursor: 105, inside: false), .edge(.end), "far from the knob, as on the bars")
        XCTAssertEqual(RecordingWaveTouch.taken(at: 290, handles: (100, 300), cursor: 290, inside: true), .edge(.end))
        XCTAssertEqual(RecordingWaveTouch.taken(at: 150, handles: (140, 170), cursor: nil, inside: true), .edge(.start), "the nearer handle")
        XCTAssertEqual(RecordingWaveTouch.taken(at: 200, handles: (100, 300), cursor: nil, inside: true), .cursor, "inside the segment")
        XCTAssertEqual(RecordingWaveTouch.taken(at: 500, handles: (100, 300), cursor: 500 + reach, inside: false), .cursor, "the cursor within reach")
        XCTAssertEqual(RecordingWaveTouch.taken(at: 500, handles: (100, 300), cursor: 500 + reach + 1, inside: false), .draw)
        XCTAssertEqual(RecordingWaveTouch.taken(at: 500, handles: (nil, nil), cursor: nil, inside: false), .draw)
    }

    /// A segment shorter than 90 pt spreads its handles apart about its middle; a longer one has them under its edges.
    func testAShortSegmentSpreadsItsHandlesApart() {
        let least = Double(PolkaMeasure.waveShortSegment)
        let spread = RecordingWaveTouch.handles(start: 100, end: 130)
        XCTAssertEqual(spread.start, 115 - least / 2)
        XCTAssertEqual(spread.end, 115 + least / 2)
        let long = RecordingWaveTouch.handles(start: 100, end: 100 + least)
        XCTAssertEqual(long.start, 100)
        XCTAssertEqual(long.end, 100 + least)
        XCTAssertNil(RecordingWaveTouch.handles(start: 100, end: nil).end, "an edge in another row")
    }

    /// A new segment only past a finger's slip, by the stylus after 10 pt; the row a place is in, by the bars laid out; a stretch's edges in a row.
    func testTheDrawThresholdTheRowOfAPlaceAndTheEdgesInARow() {
        XCTAssertFalse(RecordingWaveTouch.draws(after: far - 1, finger: true))
        XCTAssertTrue(RecordingWaveTouch.draws(after: far, finger: true))
        XCTAssertFalse(RecordingWaveTouch.draws(after: 9, finger: false))
        XCTAssertTrue(RecordingWaveTouch.draws(after: 10, finger: false))
        let bars: [Int: ClosedRange<Double>] = [0: 0...104, 1: 174...278]
        XCTAssertEqual(RecordingWaveTouch.row(at: 50, bars: bars), 0)
        XCTAssertEqual(RecordingWaveTouch.row(at: 130, bars: bars), 0, "nearer the first row's bars")
        XCTAssertEqual(RecordingWaveTouch.row(at: 150, bars: bars), 1, "drawn on into the next row")
        XCTAssertNil(RecordingWaveTouch.row(at: 50, bars: [:]))

        let rows = RecordingWaveRows(length: 100_000, width: 1130, secondWidth: 28.25)
        XCTAssertEqual(rows.rowLength, 40_000)
        let across = rows.edges(of: 30_000..<50_000, in: 0)
        XCTAssertEqual(across.start, rows.x(of: 30_000, in: 0))
        XCTAssertNil(across.end, "it ends in the next row")
        XCTAssertEqual(rows.edges(of: 30_000..<50_000, in: 1).end, rows.x(of: 50_000, in: 1))
        XCTAssertEqual(rows.edges(of: 30_000..<40_000, in: 0).end, 1130, "an end at the row's end closes in that row")
        XCTAssertNil(rows.edges(of: 30_000..<40_000, in: 1).start)
    }

    /// The scrub's stretch from the cursor, kept while it still holds the cursor; the second at an edge, never past the
    /// other edge; a stretch going round stays for one within a tenth.
    func testWhatAGestureSounds() {
        XCTAssertEqual(RecordingScrub.grain(at: 1_000, sounding: nil, length: 4_000), 1_000..<(1_000 + RecordingScrub.grain))
        XCTAssertEqual(RecordingScrub.grain(at: 1_100, sounding: 1_000..<1_250, length: 4_000), 1_000..<1_250, "the finger goes on with the sound")
        XCTAssertEqual(RecordingScrub.grain(at: 900, sounding: 1_000..<1_250, length: 4_000), 900..<1_150, "back before it: anew")
        XCTAssertEqual(RecordingScrub.grain(at: 3_900, sounding: nil, length: 4_000), 3_900..<4_000, "the recording's end")
        XCTAssertEqual(RecordingScrub.edgeSecond(at: .end, of: 2_000..<6_000), 5_000..<6_000, "«секунда до конца»")
        XCTAssertEqual(RecordingScrub.edgeSecond(at: .start, of: 2_000..<6_000), 2_000..<3_000, "«от начала»")
        XCTAssertEqual(RecordingScrub.edgeSecond(at: .end, of: 2_000..<2_400), 2_000..<2_400, "a short segment whole")
        XCTAssertTrue(RecordingScrub.near(5_000..<6_000, 5_050..<6_050))
        XCTAssertFalse(RecordingScrub.near(5_000..<6_000, 5_100..<6_100))
        XCTAssertFalse(RecordingScrub.near(nil, 5_000..<6_000))
    }

    // MARK: - «Отсюда» and «Досюда» (R-06)

    /// While its end is open the segment grows behind the cursor; an end before the start makes the two change places.
    func testTheSegmentGrowsBehindTheCursorAndAnEndBeforeTheStartSwapsTheEdges() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        XCTAssertNil(session.grown(at: 2_000), "no segment")
        session.place(at: 2_000)
        session.markEdge(.start)
        XCTAssertNil(session.grown(at: 2_000), "nothing grown yet")
        XCTAssertEqual(session.grown(at: 2_700), 2_000..<2_700, "grown behind the cursor")
        XCTAssertEqual(session.grown(at: 1_500), 1_500..<2_000, "a cursor before the start")

        session.place(at: 1_000)
        session.markEdge(.end)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 2_000), "the end before the start: swapped")
        XCTAssertEqual(session.grown(at: 3_000), 1_000..<2_000, "a whole segment grows no more")

        session.place(at: 500)
        session.markEdge(.end)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 500, end: 1_000), "«Досюда» at any moment, also before a whole one")
    }

    // MARK: - Drawing

    /// E-reccursor-13: a second finger takes back what the first began to draw, as the system does with a gesture it takes away.
    func testAPinchTakesBackWhatItsFirstFingerBeganToDraw() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        session.place(at: 500)
        session.beginDraw(at: 1_000)
        session.draw(to: 2_000, moved: far * 2)
        XCTAssertNotNil(session.player.segment, "the finger drew")
        session.endDraw(cancelled: true)
        XCTAssertNil(session.drawing)
        XCTAssertNil(session.player.segment)
        XCTAssertEqual(session.player.heard, 500)
    }

    /// Brief 4.13.10, R-02: a segment drawn by a finger moved along the wave, in either direction, with the rules of
    /// the edges set by «Отсюда» and «Досюда»: the least length, the recording's ends. Under 24 pt it is a touch, which puts the cursor; a
    /// gesture the system took away leaves the segment as it was; the playing sound waits and then goes round; the one
    /// replaced is shown dashed until the finger lifts, then has its way back.
    func testASegmentIsDrawnPastASlipWithTheRulesOfTheEdges() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        // «Повтор» off: it turns off only while a segment stands, and stays off once the segment is taken off.
        session.player.hold(segment: RecordingSegment(start: 3_000, end: 3_500))
        session.toggleRepeat()
        session.player.hold(segment: nil)
        XCTAssertFalse(session.player.cycle)
        session.beginDraw(at: 1_000)
        session.draw(to: 1_200, moved: far - 1)
        XCTAssertNil(session.player.segment, "under 24 pt nothing is drawn")
        session.endDraw()
        XCTAssertNil(session.drawing)
        XCTAssertEqual(session.player.heard, 1_000, "the cursor where the finger came down")
        session.beginDraw(at: 2_000)
        session.draw(to: 2_900, moved: far - 1)
        session.endDraw(cancelled: true)
        XCTAssertEqual(session.player.heard, 1_000, "taken away: nothing")
        XCTAssertFalse(session.player.cycle)

        session.beginDraw(at: 1_000)
        session.draw(to: 1_040, moved: far)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 1_000 + RecordingSegment.least), "never shorter than the least")
        session.draw(to: 9_000, moved: far * 2)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 4_000), "no further than the recording")
        session.draw(to: 200, moved: far * 2)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 200, end: 1_000), "drawn to the left")
        session.endDraw()
        XCTAssertTrue(session.player.cycle, "«Повтор» comes on, as with «Досюда»")
        XCTAssertEqual(session.player.heard, 200, "the cursor at the new segment's start, the sound standing (E-reccursor-14)")
        XCTAssertNil(session.notice, "nothing was replaced")

        let drawn = RecordingSegment(start: 200, end: 1_000)
        session.beginDraw(at: 2_000)
        session.draw(to: 2_500, moved: far)
        XCTAssertEqual(session.replaced, 200..<1_000, "the one before, dashed while the finger draws")
        session.endDraw(cancelled: true)
        XCTAssertEqual(session.player.segment, drawn, "a gesture taken away changes nothing")
        XCTAssertNil(session.replaced)

        session.play()
        XCTAssertEqual(session.player.state, .playing)
        session.beginDraw(at: 2_000)
        XCTAssertEqual(session.player.state, .playing, "the finger down alone does not stop the sound")
        session.draw(to: 3_000, moved: far)
        XCTAssertEqual(session.player.state, .stopped, "the sound waits while the finger draws")
        session.endDraw()
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 2_000, end: 3_000))
        XCTAssertEqual(session.player.state, .playing, "and goes round the new segment")
        XCTAssertTrue((2_000..<3_000).contains(session.player.heard), "\(session.player.heard)")
        XCTAssertEqual(session.notice?.bringsBack, true, "the whole segment it replaced has its way back")
        XCTAssertEqual(session.notice?.backTitle, session.text["polkaRecording.bringBack"])
        session.play()
        session.bringBack()
        XCTAssertEqual(session.player.segment, drawn)
    }

    /// E-recsaved-9: a gesture that went without telling its end (iPadOS 17 tells none of a gesture taken away) leaves
    /// no drawing open: the next one takes it back first, as cancelled, so the segment before is the segment and the
    /// sound that waited plays on.
    func testADrawingWhoseGestureNeverToldItsEndIsTakenBackByTheNext() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let own = RecordingSegment(start: 200, end: 900)
        session.player.hold(segment: own)
        session.play()
        session.beginDraw(at: 2_000)
        session.draw(to: 3_000, moved: far)
        XCTAssertEqual(session.player.state, .stopped)

        session.beginDraw(at: 1_500)
        XCTAssertEqual(session.player.segment, own, "the drawing left open is taken back")
        XCTAssertEqual(session.player.state, .playing, "and the sound it made wait plays on")
        XCTAssertEqual(session.drawing?.anchor, 1_500, "the new one begins its own")
        XCTAssertEqual(session.drawing?.before, own)
        session.draw(to: 1_900, moved: far)
        session.endDraw()
        session.play()
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_500, end: 1_900))
        XCTAssertNil(session.drawing)
    }

    /// E-recwave-1: a sound that waited for a finger and plays on does not take the wave the musician moved; the next Play does.
    func testTheWaveMovedByHandStaysAsTheFingerLetsTheSoundGoOn() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        session.player.hold(segment: RecordingSegment(start: 500, end: 2_000))
        session.play()
        XCTAssertTrue(session.sheet.follows)
        session.sheet.lead(to: 2_000)
        session.beginDraw(.edge(.end), at: 2_000)
        session.draw(to: 3_000, moved: far)
        session.endDraw()
        XCTAssertEqual(session.player.state, .playing)
        XCTAssertFalse(session.sheet.follows)
        session.play()
        session.play()
        XCTAssertTrue(session.sheet.follows)
    }

    // MARK: - The cursor and the edges dragged (R-03, R-04)

    /// R-04: the cursor dragged goes under the finger and the sound follows it; the playing waits meanwhile and goes on
    /// when the finger lifts; a drag taken away puts the cursor back.
    func testTheCursorDraggedPausesThePlayingAndItGoesOnAtRelease() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        session.place(at: 1_000)
        session.play()
        XCTAssertEqual(session.player.state, .playing)
        session.beginDraw(.cursor, at: 1_000)
        session.draw(to: 2_000, moved: 1)
        XCTAssertEqual(session.player.state, .stopped, "the playing waits for the finger, at once")
        XCTAssertEqual(session.player.heard, 2_000, "the cursor under the finger")
        session.draw(to: 2_300, moved: far)
        XCTAssertEqual(session.player.heard, 2_300)
        XCTAssertNil(session.player.segment, "the cursor draws no segment")
        session.endDraw()
        XCTAssertEqual(session.player.state, .playing, "let go, the playing goes on from there")
        XCTAssertGreaterThanOrEqual(session.player.heard, 2_300)

        session.play()
        session.place(at: 500)
        session.beginDraw(.cursor, at: 500)
        session.draw(to: 3_000, moved: far)
        session.endDraw(cancelled: true)
        XCTAssertEqual(session.player.heard, 500, "a drag taken away puts the cursor back")
        XCTAssertEqual(session.player.state, .stopped, "it did not play, and does not now")
    }

    /// E-reccursor-17: with the sound standing the player tells of no change as the finger lifts, and the screen is still
    /// told, so «звук идёт за пальцем» goes with the finger.
    func testTheScreenIsToldThatTheFingerLeftTheCursor() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        session.beginDraw(.cursor, at: 1_000)
        session.draw(to: 2_000, moved: far)
        var moves = 0, told = 0
        let player = session.player.objectWillChange.sink { moves += 1 }
        let screen = session.objectWillChange.sink { told += 1 }
        defer { [player, screen].forEach { $0.cancel() } }
        session.endDraw()
        XCTAssertNil(session.drawing)
        XCTAssertEqual(moves, 0, "the player told nothing")
        XCTAssertGreaterThan(told, 0)
    }

    /// R-03: an edge's handle moves its edge as far as the finger, from where the edge stood (a spread handle is beside
    /// it), while the playing waits; a drag taken away puts the segment back.
    func testAnEdgeDraggedMovesByTheFingersWayAndTheSoundWaits() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let own = RecordingSegment(start: 1_000, end: 2_000)
        session.player.hold(segment: own)
        session.play()
        session.beginDraw(.edge(.end), at: 2_200)
        session.draw(to: 2_700, moved: far)
        XCTAssertEqual(session.player.state, .stopped, "the playing waits")
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 2_500), "by the finger's way, not to the finger")
        session.endDraw()
        XCTAssertEqual(session.player.state, .playing, "and goes on")
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 2_500))

        session.play()
        session.beginDraw(.edge(.start), at: 1_000)
        session.draw(to: 300, moved: far)
        XCTAssertEqual(session.player.segment?.start, 300)
        session.endDraw(cancelled: true)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 2_500), "taken away: as it was")
    }
}
