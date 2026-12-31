import XCTest

@testable import MotiffLab

/// The facade's answers of the musician's own phrases as data (tests/contracts/facade-answers/phrases.marks.json, read
/// as FacadeAnswerFixturesTests reads its files): they decode into the app's typed answers (PhraseAnswers.swift) and
/// from those into what the features read.
final class PhraseAnswerFixturesTests: FacadeFixturesCase {
    /// The musician's own phrases (contract 18, decision record 0043): none in a piece just opened; then each edit's
    /// phrases with their bar and beat, parts and names, the state the project keeps with the one before it (a step of
    /// Undo), the place stopped at, the sections' letters over them, the neighbour a shelf arrow goes to, and two places
    /// compared bar by bar.
    func testTheOwnPhrasesDecode() throws {
        let answers = try FacadeAnswerFixturesTests.answers("phrases.marks")
        XCTAssertEqual(answers.count, 13)
        let read = try answers.filter { $0.request?["cursor"] == nil && $0.request?["first"] == nil }.map { try XCTUnwrap(PiecePhrases(answer: $0.text), "\(reported)") }
        XCTAssertEqual(reported, [])

        XCTAssertEqual(read[0].units, [], "nothing finds phrases")
        XCTAssertEqual(read[0].sections, [])
        XCTAssertEqual(read[0].state, PhraseState(spans: [], cuts: [], names: [], partNames: [], remembered: nil))
        XCTAssertNil(read[0].previous, "no edit")
        XCTAssertEqual(read[0].unmarked, 0..<75600, "with no phrases the whole piece is unmarked")

        let first = try XCTUnwrap(read[1].unit(1), "a boundary set: the phrase from the piece's start to it")
        XCTAssertEqual([first.onset, first.end], [0, 2880])
        XCTAssertEqual([first.startBar, first.startBeat], [0, 3], "the upbeat")
        XCTAssertEqual(first.name, "")
        XCTAssertEqual(first.splitLetters, ["a", "b"], "the letters «Разделить здесь» would give its parts")
        XCTAssertEqual(read[1].previous, read[0].state, "the state before the edit: its Undo")
        XCTAssertEqual(read[1].state.spans, [KeptSpan(onset: 0, end: 2880)], "the state it left: Undo's expected")

        XCTAssertEqual(read[2].units.map(\.number), [1, 2])
        XCTAssertEqual(read[2].unmarked, 5760..<75600, "after the last boundary the rest is unmarked, no phrase")
        XCTAssertEqual(read[2].pieceEnd, 75600)
        XCTAssertEqual(read[2].sections.map(\.label), ["A", "A′"], "the form over the musician's phrases")
        XCTAssertEqual(read[2].sections.first?.sharesWith, ["section_2"])
        XCTAssertEqual([read[2].sections[1].selectableOnset, read[2].sections[1].selectableEnd], [2880, 5760], "a tap selects all of it")

        let divided = try XCTUnwrap(read[3].unit(2))
        XCTAssertEqual(divided.parts.map(\.letter), ["a", "b"], "«2a», «2b»")
        XCTAssertEqual(divided.parts.map { [$0.onset, $0.end] }, [[2880, 4320], [4320, 5760]])
        XCTAssertEqual(divided.splitLetters, ["a", "b", "c"], "one more than it has")
        XCTAssertEqual(read[3].state.cuts, [4320])
        XCTAssertEqual(read[4].unit(2)?.name, "Ответ")
        XCTAssertEqual(read[4].state.names, [PhraseState.Name(at: 2880, name: "Ответ")], "a name is kept by where its phrase starts")
        XCTAssertEqual(read[5].unit(2)?.parts.map(\.name), ["", "повтор"])

        XCTAssertEqual(read[6].units.map(\.end), [2520, 5760], "a boundary moved to the note nearest")
        XCTAssertEqual(read[6].unit(2)?.name, "Ответ", "its name went with it")
        XCTAssertEqual(read[6].previous?.spans.map(\.end), [2880, 5760])

        XCTAssertEqual(read[7].state.remembered, 4320, "the place an earlier version kept goes with the state")
        XCTAssertEqual(read[8].unit(2)?.parts, [], "the part's boundary removed")

        XCTAssertEqual(read[9].units.map { [$0.onset, $0.end] }, [[0, 2520], [2520, 5760], [7680, 10560]], "a place made a phrase, apart from the others")
        XCTAssertEqual(read[9].unmarked, 10560..<75600)
        XCTAssertEqual(PiecePhrases.freeStarts(read[9].units), [7680], "a boundary of its own, which no phrase before shares")
        XCTAssertEqual(read[9].alone(at: 7680)?.number, 3)
        XCTAssertNil(read[9].alone(at: 2520), "two phrases share it")
        XCTAssertEqual(read[10].units.map { [$0.onset, $0.end] }, [[2520, 5760], [7680, 10560]], "the first taken away, the others where they were")
        XCTAssertEqual(read[10].units.map(\.number), [1, 2], "each counts one less")
        XCTAssertEqual(read[10].units.first?.name, "Ответ", "and keeps its name")
        XCTAssertEqual(read[10].previous, read[9].state, "«Вернуть» brings it back")

        let asked = try XCTUnwrap(FacadeAnswerFixturesTests.answers("phrases.marks", call: "phrases.neighbour").first)
        let neighbour = try XCTUnwrap(FacadeAnswer.decode(PhraseNeighbourAnswer.self, asked.text, of: "phrases.neighbour"), "\(reported)")
        XCTAssertEqual(neighbour.place, SpanAnswer(onset: 2520, end: 4320), "from part b back to part a")

        let compared = try XCTUnwrap(FacadeAnswerFixturesTests.answers("phrases.marks", call: "places.compare").first)
        let bars = try XCTUnwrap(FacadeAnswer.decode(PlacesCompareAnswer.self, compared.text, of: "places.compare"), "\(reported)")
        XCTAssertEqual(bars.are, .differing)
        XCTAssertEqual(bars.bars.map(\.same), [true, true, true, false, false], "two places bar by bar")
        XCTAssertEqual(bars.differences.map(\.lines), [["G♯ → C"], ["C, E → A"]])
        XCTAssertEqual(bars.differences.first?.second.hear?.ticks, 3840..<5280, "from the bar before it")
        XCTAssertEqual(bars.bars.last, PlacesCompareAnswer.Bar(first: 4, second: 8, same: false))
    }
}
