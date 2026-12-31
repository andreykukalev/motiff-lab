import XCTest

@testable import MotiffLab

/// Two places compared (PolkaComparison, PolkaPlaceBeside; canvas F-07, F-19, B-21): how they are called, what each button plays and what the
/// page is told, over music-core's answer.
final class PolkaComparisonTests: XCTestCase {
    private let russian = UIText(language: "ru")

    /// Bars of four quarters from bar 1.
    private let beats = BarBeats(marks: (0..<48).map { (beat: Int) -> BarBeats.Mark in
        BarBeats.Mark(at: Double(beat * 480), place: BarBeat(bar: beat / 4 + 1, beat: beat % 4 + 1))
    })

    /// Bars 1–4 beside 5–8: bar 3 differs from 7, and bar 8 has nothing opposite; every quarter sounds.
    private func comparison(_ differences: String? = nil, notes: [PlaybackNote]? = nil, are: String = "differing") throws -> PolkaComparison {
        let marked = differences ?? """
        {"from": 2, "to": 2, "lines": ["E → D"], "spoken": "E, во второй D", "first": {"notes": ["r0_a"], "hear": {"onset": 1920, "end": 5760}},
         "second": {"notes": ["r1_b"], "hear": {"onset": 9600, "end": 13440}}},
        {"from": 3, "to": 3, "lines": ["8. есть только во второй"], "spoken": "такт 8 есть только во второй", "first": {"notes": [], "hear": null},
         "second": {"notes": ["r1_c"], "hear": {"onset": 11520, "end": 15360}}}
        """
        let answer = """
        {"are": "\(are)", "semitones": 0, "line": "Отличаются: 3. и 7.", "spoken": "Отличаются: такт 3 и такт 7",
         "bars": [{"first": 1, "second": 5, "same": true}, {"first": 2, "second": 6, "same": true}, {"first": 3, "second": 7, "same": false}, {"first": null, "second": 8, "same": false}],
         "folds": [{"from": 0, "to": 1, "first": {"onset": 0, "end": 3840}, "second": {"onset": 7680, "end": 11520}}], "differences": [\(marked)], "document": "<mei/>"}
        """
        let places = [0.0..<5760, 7680.0..<15360].map { PolkaPlaceBeside($0, phrases: nil, beats: beats) }
        let quarters = notes ?? (0..<48).map { PlaybackNote(onset: Double($0 * 480), duration: 480, pitch: 60, velocity: 64) }
        return PolkaComparison(places: places, answer: try XCTUnwrap(FacadeAnswer.decode(PlacesCompareAnswer.self, answer, of: "places.compare")), notes: [quarters, quarters])
    }

    /// «Сыграть отличия»: each from the bar before it, the first place's and then the second's; a frame touched plays only its own.
    func testTheDifferencesAreHeardInTurn() throws {
        let comparison = try comparison()
        XCTAssertEqual(comparison.main, .differences)
        let steps = comparison.steps(of: .differences)
        XCTAssertEqual(steps.map(\.difference), [0, 0, 1])
        XCTAssertEqual(steps.map(\.side), [0, 1, 1], "nothing of the first is opposite bar 8")
        XCTAssertEqual(steps.map { $0.pass.bars }, [1920..<5760, 9600..<13440, 11520..<15360])
        XCTAssertEqual(steps[0].pass.notes.map(\.onset), (4..<12).map { Double($0 * 480) })
        XCTAssertEqual(comparison.steps(of: .difference(1)).map(\.side), [1])
        XCTAssertEqual(comparison.steps(of: .difference(2)).count, 0)
    }

    /// With nothing marked both places are heard whole; a place with no notes is passed over.
    func testWithNoDifferencesBothAreHeardWhole() throws {
        let comparison = try comparison("")
        XCTAssertEqual(comparison.main, .both)
        XCTAssertEqual(comparison.mainTitle, "polkaPiece.compare.playBoth.places")
        XCTAssertEqual(comparison.steps(of: .both).map { $0.pass.bars }, [0..<5760, 7680..<15360])
        let one = try self.comparison("", notes: [PlaybackNote(onset: 0, duration: 480, pitch: 60, velocity: 64)])
        XCTAssertEqual(one.steps(of: .both).map(\.side), [0])
    }

    func testThePageIsToldTheRowsTheBarsAndWhatDiffers() throws {
        let comparison = try comparison()
        XCTAssertEqual(comparison.bars(of: 0), [BarSpan(3, 3), BarSpan(7, 7)])
        XCTAssertEqual(comparison.bars(of: 1), [nil, BarSpan(8, 8)])
        let shown = comparison.shown("<svg/>", beats: beats, size: 1.2, russian)
        XCTAssertEqual(shown.rows[0], .init(number: "", name: "", address: "1–3", spoken: "такты 1–3", play: "Слушать: такты 1–3", pause: "Пауза"))
        XCTAssertEqual(shown.bars.map(\.first), ["1.", "2.", "3.", ""])
        XCTAssertEqual(shown.bars.map(\.second), ["5.", "6.", "7.", "8."])
        XCTAssertEqual(shown.differences[0], .init(from: 2, to: 2, lines: ["E → D"], spoken: "Отличие, такт 3, такт 7: E, во второй D. Сыграть", notes: ["r0_a", "r1_b"]))
        XCTAssertEqual(shown.folds, [.init(from: 0, to: 1, first: "1–2", second: "5–6", word: "одинаково", spoken: "такты 1–2 и такты 5–6: одинаково. Показать")])
        XCTAssertEqual(shown.text, 1.2)
        XCTAssertTrue(shown.compared)
    }

    /// Too little in common, or other meters: the page is told that nothing is marked, so that it is not all grey as the same is.
    func testThePageIsToldWhenNothingIsMarked() throws {
        let shown = try ["same", "littleInCommon", "otherMeter"].map { try comparison("", are: $0).shown("<svg/>", beats: beats, size: 1, russian).compared }
        XCTAssertEqual(shown, [true, false, false])
    }

    /// Notes heard in the first place's key stay within the octave they can be moved by.
    func testTheSecondPlaceIsHeardWithinAnOctave() {
        XCTAssertEqual([-5, 12, 14, -17, 25, 26, -36].map(PlayerSound.withinAnOctave), [-5, 12, 2, -5, 1, 2, 0])
    }

    /// Few notes are spread over the page, twice as far as they stand at most; many stay as they are.
    func testAShortLineIsSpread() {
        XCTAssertEqual(CompareEngraver.room(in: 1194), 1094)
        XCTAssertEqual(CompareEngraver.room(in: 834), 786)
        XCTAssertEqual(CompareEngraver.wide(natural: 600, room: 1000), 800)
        XCTAssertEqual(CompareEngraver.wide(natural: 300, room: 1000), 600)
        XCTAssertNil(CompareEngraver.wide(natural: 900, room: 1000))
    }
}
