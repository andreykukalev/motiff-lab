import XCTest

@testable import MotiffLab

/// The engine's loop over a phrase that starts with an upbeat and ends inside a bar (Andrei, 23.12).
extension PlaybackEngineTests {
    /// The loop over phrase 1 of «К Элизе», «0.3–4.2», sounds its upbeat once a round. The place ends where phrase 2's
    /// upbeat starts, at beat 3 of bar 4 (tick 2880), so a round sounds the upbeat at 0 and never that one after it.
    func testALoopOverAPhraseWithAnUpbeatSoundsItOnceARound() throws {
        let beats = BarBeats(marks: (0...13).map { beat in
            BarBeats.Mark(at: Double(beat * 240), place: BarBeat(bar: (beat + 2) / 3, beat: (beat + 2) % 3 + 1))
        })
        let phrase = BarSpan(bars: 0...4, to: BarBeat(bar: 4, beat: 2), pickup: beats.pickupBeat)
        XCTAssertEqual(phrase.text, "0.3–4.2")
        let loop = try XCTUnwrap(beats.ticks(of: phrase))
        XCTAssertEqual(loop, 0..<2_880)
        let e = engine()
        source(e, "a", [(0, 120), (2_880, 120)])
        e.handle(.activeSources(["a"]))
        e.handle(.loop(start: loop.lowerBound, end: loop.upperBound))
        e.handle(.play)

        let round = quarter * 6
        XCTAssertEqual(noteStarts(e.render(frames: frames(Double(round * 2 + 100)))), [0, round, round * 2])
    }
}
