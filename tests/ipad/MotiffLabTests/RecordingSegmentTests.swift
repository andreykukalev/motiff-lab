import XCTest

@testable import MotiffLab

/// The segment of a recording picked up by ear (2.0 stage 2; brief 4.13.10, canvas B-145 and B-146): the rules of its two
/// edges in whole milliseconds, and what the app's one playback model, its tick a millisecond, decides for it: «Досюда»
/// starts the loop, and a touch inside, before or after a looping segment.
final class RecordingSegmentTests: XCTestCase {
    private let length = 120_000

    func off_testFromHereStartsASegmentWithItsEndOpen() {
        let segment = RecordingSegment.from(12_000, length: length)
        XCTAssertEqual(segment, RecordingSegment(start: 12_000, end: nil))
        XCTAssertNil(segment.range, "nothing loops until it has its end")
        XCTAssertEqual(RecordingSegment.from(-5, length: length).start, 0)
        XCTAssertEqual(RecordingSegment.from(length, length: length).start, length - RecordingSegment.least, "E-recloop-1: room for an end")
    }

    func off_testUntilHereEndsItWhereTheSoundIs() {
        let open = RecordingSegment.from(12_000, length: length)
        let closed = RecordingSegment.until(26_000, after: open, length: length)
        XCTAssertEqual(closed, RecordingSegment(start: 12_000, end: 26_000))
        XCTAssertEqual(closed.range, 12_000.0..<26_000.0, "the model's selection, a millisecond its tick")
        XCTAssertEqual(RecordingSegment.until(9_000, after: nil, length: length), RecordingSegment(start: 0, end: 9_000), "with no start, from the recording's")
        XCTAssertEqual(
            RecordingSegment.until(5_000, after: open, length: length), RecordingSegment(start: 5_000, end: 12_000),
            "E-recloop-2: pressed before the start, the two moments in the order of time"
        )
        XCTAssertEqual(
            RecordingSegment.until(30_000, after: closed, length: length), RecordingSegment(start: 12_000, end: 30_000),
            "a segment that has its end takes the new one"
        )
    }

    /// E-recloop-3: a segment is never shorter than the least, a step.
    func off_testASegmentIsAtLeastOneStepLong() {
        let open = RecordingSegment.from(12_000, length: length)
        XCTAssertEqual(RecordingSegment.until(12_030, after: open, length: length), RecordingSegment(start: 12_000, end: 12_100))
        XCTAssertEqual(RecordingSegment.between(119_990, 119_995, length: length), RecordingSegment(start: 119_900, end: 120_000), "at the end, its start goes earlier")
        XCTAssertEqual(RecordingSegment.between(10, 20, length: 60), RecordingSegment(start: 0, end: 60), "a recording shorter than the least: all of it")
        XCTAssertNil(RecordingSegment.between(10, 20, length: 0).range, "a recording with no length has no segment to loop")
    }

    func off_testASegmentDrawnTakesItsTwoMomentsInAnyOrderWithinTheRecording() {
        XCTAssertEqual(RecordingSegment.between(30_000, 10_000, length: length), RecordingSegment(start: 10_000, end: 30_000))
        XCTAssertEqual(RecordingSegment.between(-400, 999_999, length: length), RecordingSegment(start: 0, end: length))
    }

    /// B-146: «Чуть раньше» and «Чуть позже» move an edge a tenth of a second. E-recloop-4: it stops at the recording's
    /// ends and the least segment from the other edge.
    func off_testAnEdgeMovesByAStepAndStopsAtTheRecordingAndTheOtherEdge() {
        let step = RecordingSegment.step
        XCTAssertEqual(step, 100)
        let segment = RecordingSegment(start: 12_400, end: 25_800)
        XCTAssertEqual(segment.moved(.start, by: -step, length: length), RecordingSegment(start: 12_300, end: 25_800))
        XCTAssertEqual(segment.moved(.start, by: step, length: length), RecordingSegment(start: 12_500, end: 25_800))
        XCTAssertEqual(segment.moved(.end, by: -step, length: length), RecordingSegment(start: 12_400, end: 25_700))
        XCTAssertEqual(segment.moved(.end, by: step, length: length), RecordingSegment(start: 12_400, end: 25_900))
        XCTAssertEqual(RecordingSegment(start: 50, end: 500).moved(.start, by: -step, length: length).start, 0)
        XCTAssertEqual(RecordingSegment(start: 50, end: 119_950).moved(.end, by: step, length: length).end, length)
        let short = RecordingSegment(start: 1_000, end: 1_150)
        XCTAssertEqual(short.moved(.start, by: step, length: length), RecordingSegment(start: 1_050, end: 1_150), "the end never moves for the start")
        XCTAssertEqual(short.moved(.end, by: -step, length: length), RecordingSegment(start: 1_000, end: 1_100))
        XCTAssertEqual(short.moved(.end, by: -5_000, length: length), RecordingSegment(start: 1_000, end: 1_100), "never past the other edge")
    }

    func off_testAnOpenEndHasNothingToMoveAndItsStartLeavesRoom() {
        let open = RecordingSegment.from(12_000, length: length)
        XCTAssertEqual(open.moved(.end, by: RecordingSegment.step, length: length), open)
        XCTAssertEqual(open.moved(.start, by: -RecordingSegment.step, length: length).start, 11_900)
        XCTAssertEqual(RecordingSegment(start: 119_850, end: nil).moved(.start, by: RecordingSegment.step, length: length).start, 119_900)
    }

    func off_testASegmentReadBackIsHeldWithinTheRecording() {
        let kept = RecordingSegment(start: 12_400, end: 25_800)
        XCTAssertEqual(kept.within(length), kept)
        XCTAssertEqual(RecordingSegment(start: 500_000, end: 900_000).within(length), RecordingSegment(start: 119_900, end: 120_000))
        XCTAssertEqual(RecordingSegment(start: 500_000, end: nil).within(length), RecordingSegment(start: 119_900, end: nil))
    }

    private func state(_ selection: Range<Double>?, loop: Bool, at: Double, playing: Bool, leadIn: Bool = false) -> PlaybackModel.State {
        PlaybackModel.State(selection: selection, loop: loop, tick: at, transport: playing ? .playing : .stopped, leadIn: leadIn)
    }

    /// «Досюда» is the model's selection appearing (T9): «Повтор» turns on, and a sound that plays goes to the segment's
    /// start at once. E-recloop-5: paused, the place stays and Play names the start (T2).
    func off_testUntilHereStartsTheLoopAtOnceWhileItPlaysAndWaitsForPlayWhilePaused() {
        let segment = 12_000.0..<26_000.0
        let playing = PlaybackModel.next(state(nil, loop: false, at: 26_000, playing: true), .select(segment))
        XCTAssertTrue(playing.state.loop)
        XCTAssertEqual(playing.steps, [.loop(segment), .seek(12_000)])
        let paused = PlaybackModel.next(state(nil, loop: true, at: 26_000, playing: false), .select(segment))
        XCTAssertEqual(paused.steps, [.loop(segment)])
        XCTAssertEqual(PlaybackModel.view(of: paused.state).at, 12_000)
        XCTAssertEqual(PlaybackModel.next(paused.state, .press).steps, [.seek(12_000), .play])
    }

    /// Brief 6.8.4, rule 4 («Повтор привязан к месту»): a touch inside a looping segment plays on inside it; before it, the sound
    /// leads into the loop; after it, the sound plays on and the loop waits. «Повтор» stays on in all three.
    func off_testATouchInsideBeforeAndAfterALoopingSegment() {
        let segment = 12_000.0..<26_000.0
        let looping = state(segment, loop: true, at: 15_000, playing: true)
        let inside = PlaybackModel.next(looping, .place(20_000))
        XCTAssertEqual(inside.steps, [.seek(20_000)])
        XCTAssertTrue(inside.state.loop && !inside.state.leadIn)
        for outside in [5_000.0, 40_000.0] {
            let decided = PlaybackModel.next(looping, .place(outside))
            XCTAssertEqual(decided.steps, [.seek(outside)])
            XCTAssertTrue(decided.state.loop && decided.state.leadIn, "at \(outside)")
        }
        let waiting = state(segment, loop: true, at: 5_000, playing: false, leadIn: true)
        XCTAssertEqual(PlaybackModel.next(waiting, .press).steps, [.loopOff, .play, .loop(segment)], "Play plays from there into the loop")
    }

    /// An edge moved is the model's selection changed (T10): a sound the segment no longer holds goes to its start;
    /// «Отсюда» again is the selection gone (T11): «Повтор» is kept for the next segment.
    func off_testAnEdgeMovedPastTheSoundSendsItToTheStartAndFromHereAgainKeepsTheLoopForLater() {
        let shorter = 12_000.0..<25_900.0
        let nudged = PlaybackModel.next(state(12_000..<26_000, loop: true, at: 25_950, playing: true), .select(shorter))
        XCTAssertEqual(nudged.steps, [.loop(shorter), .seek(12_000)])
        let opened = PlaybackModel.next(state(12_000..<26_000, loop: true, at: 15_000, playing: true), .select(nil))
        XCTAssertEqual(opened.steps, [.loopOff])
        XCTAssertTrue(opened.state.loop)
    }
}
