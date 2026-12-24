import XCTest

@testable import MotiffLab

/// The piece map's «Знакомство» and «Сыграть сразу» and the Contents' memo (v1.15 plan items 3 and 4): words over
/// music-core's `dna` and `tempo` answers only, and entries only where music-core says the way runs (E-map-1 to 3).
final class DnaIntroTests: XCTestCase {
    private let text = UIText(language: "en")

    private func section(_ id: String, _ label: String, bars: ClosedRange<Int>) -> FormSection {
        let onset = Double((bars.lowerBound - 1) * 1440)
        let end = Double(bars.upperBound * 1440)
        return FormSection(id: id, label: label, onset: onset, end: end, firstBar: bars.lowerBound, lastBar: bars.upperBound,
                           sharesWith: [], selectableOnset: onset, selectableEnd: min(end, onset + 5760))
    }

    private func idea(_ id: String, fromSelection: Bool, _ onset: Double, _ end: Double) -> DnaMap.Idea {
        DnaMap.Idea(id: id, title: "Idea \(id)", summary: "Heard twice", fromSelection: fromSelection, onset: onset, end: end, marks: [])
    }

    /// A map as music-core answers it for a piece of two sections in A minor, 3/4 then 2/4.
    private func map(chips: [String]) -> DnaMap {
        var map = DnaMap()
        map.firstBar = 1
        map.lastBar = 12
        map.form = [section("section_1", "A", bars: 1...8), section("section_2", "B", bars: 9...12)]
        map.newMaterial = [1, 2, 3, 4, 9, 10]
        map.meter = [.init(signature: "3/4", firstBar: 1, lastBar: 8), .init(signature: "2/4", firstBar: 9, lastBar: 12)]
        map.keys = [
            DnaMap.Key(label: "A minor", minor: true, inferred: false, onset: 0, end: 5760),
            DnaMap.Key(label: "C major", minor: false, inferred: false, onset: 5760, end: 8640),
            DnaMap.Key(label: "C major", minor: false, inferred: false, onset: 8640, end: 11520),
        ]
        map.mainChords = [
            .init(symbol: "Am", degree: "i", function: "tonic", bars: [1, 2, 5, 6]),
            .init(symbol: "E", degree: "V", function: "dominant", bars: [3, 4]),
            .init(symbol: "C", degree: "III", function: "none", bars: [9]),
        ]
        map.playNow = .init(section: "section_1", chips: chips)
        map.ideas = [idea("selection", fromSelection: true, 2880, 4320), idea("idea_1", fromSelection: false, 0, 1440)]
        return map
    }

    func off_testTheTempoAnswerIsReadInQuarterNotesAMinute() throws {
        let tempo = try XCTUnwrap(MapTempo(answer: #"{"inferred": false, "usual": 723, "changes": [{"firstBar": 9, "lastBar": 12, "text": "Slower"}]}"#))
        XCTAssertEqual(tempo.quarterNotesPerMinute, 72, "tenths, rounded")
        XCTAssertEqual(tempo.changes, [MapTempo.Change(firstBar: 9, lastBar: 12, text: "Slower")])
        XCTAssertNil(MapTempo(answer: #"{"inferred": false, "usual": null, "changes": []}"#)?.quarterNotesPerMinute)
        XCTAssertNil(MapTempo(answer: #"{"error": {"code": "unavailable"}}"#), "a refusal is no tempo")
    }

    /// What the doors lane's «Знакомство» line counts.
    func off_testTheMapCountsSectionsBarsAndNewBars() {
        let map = map(chips: [])
        XCTAssertEqual(map.sectionCount, 2)
        XCTAssertEqual(map.barCount, 12)
        XCTAssertEqual(map.newBarCount, 6)
        XCTAssertEqual(DnaMap().barCount, 1, "an empty map reads bar 1 to 1")
    }
}
