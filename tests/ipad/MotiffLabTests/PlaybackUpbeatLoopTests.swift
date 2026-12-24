import XCTest

@testable import MotiffLab

/// The engine's loop over a phrase that starts with an upbeat and ends inside a bar (Andrei, 23.12), and over a place whose
/// start a note is held over.
extension PlaybackEngineTests {
    /// The loop over phrase 1 of «К Элизе», «0.3–4.2», sounds its upbeat once a round. The place ends where phrase 2's
    /// upbeat starts, at beat 3 of bar 4 (tick 2880), so a round sounds the upbeat at 0 and never that one after it.
    func off_testALoopOverAPhraseWithAnUpbeatSoundsItOnceARound() throws {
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

    /// Every round starts as the first one does: a note begun before the place and still sounding there (a held bass, a
    /// tied note) is struck again at each round's start, with a count before the first round and at another speed too.
    func off_testEveryRoundStrikesTheNotesHeldOverThePlacesStart() {
        for (counted, speed) in [(false, 1), (true, 1), (false, 0.5)] {
            let beat = Int(Double(quarter) / speed)
            let count = counted ? beat * 2 : 0
            let e = engine(bars: CountInTests.bars(2, of: 480, count: 480))
            source(e, "a", [(480, 720), (1_440, 240)])
            e.handle(.activeSources(["a"]))
            e.handle(.rate(speed))
            e.handle(.loop(start: 960, end: 1_920))
            e.handle(.start(counted: counted))

            let out = e.render(frames: frames(Double(count + beat * 6)))
            let starts = noteStarts(Array(out[count..<(count + beat * 6)]))
            XCTAssertEqual(starts, (0..<6).map { $0 * beat }, "counted \(counted), speed \(speed)")
        }
    }

    /// A note that ends where the place starts belongs to what is before it, in every round.
    func off_testNoRoundStrikesANoteThatEndsAtThePlacesStart() {
        let e = engine()
        source(e, "a", [(480, 480), (1_440, 240)])
        e.handle(.activeSources(["a"]))
        e.handle(.loop(start: 960, end: 1_920))
        e.handle(.play)

        XCTAssertEqual(noteStarts(e.render(frames: frames(Double(quarter * 6)))), [quarter, quarter * 3, quarter * 5])
    }
}
