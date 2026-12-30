import XCTest

@testable import MotiffLab

/// The assistant's answer as the app reads it (docs/assistant-answer.md): every example of the contract, one for each board
/// of the answer, which music-core's test writes; what an iPad older than the reply leaves out; and what a tap opens.
final class AssistantAnswerTests: XCTestCase {
    /// The examples of tests/contracts/assistant-answers.json, by their id.
    private func examples() throws -> [String: JSONValue] {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("contracts/assistant-answers.json")
        let cases = try XCTUnwrap(JSONValue.parse(Data(contentsOf: file)))["cases"]?.items ?? []
        return Dictionary(uniqueKeysWithValues: cases.compactMap { one in one["id"]?.string.map { ($0, one) } })
    }

    private func answer(_ example: String) throws -> AssistantAnswer {
        guard case let .answer(read)? = AssistantReply(try XCTUnwrap(try examples()[example]?["reply"])) else {
            struct NotRead: Error { let example: String }
            throw NotRead(example: example)
        }
        return read.answer
    }

    /// The smallest answer a reply may hold, with the lists the test names.
    private func reply(_ lists: String) -> JSONValue {
        JSONValue.parse(#"{"kind": "answer", "text": "x", "answer": {"lead": [{"text": "x"}], "more": [], "missing": [], "facts": [], "terms": [], \#(lists)}}"#)!
    }

    func testEveryExampleIsReadWholeAndKeptAsItCame() throws {
        let examples = try self.examples()
        XCTAssertGreaterThanOrEqual(examples.count, 8)
        for (id, example) in examples {
            let shape = try XCTUnwrap(example["reply"]?["answer"], id)
            guard case let .answer(read)? = AssistantReply(example["reply"]!) else { return XCTFail("\(id) is not read") }
            XCTAssertEqual(read.text, example["reply"]?["text"]?.string, id)
            XCTAssertEqual(JSONValue.parse(try JSONEncoder().encode(read.answer)), shape, "\(id): nothing left out, nothing added")
        }
    }

    /// The app's own answers (`assistant.ready`): a harmony's moves by rows, places to go to, and actions with no part over them.
    func testAReadyAnswerIsReadAndKeptAsItCame() throws {
        let json = #"""
            {"lead": [{"text": "Am"}], "more": [
              {"kind": "rows", "chords": true, "rows": [{"bars": {"from": 2, "to": 4}, "text": "Am → E → Am"}]},
              {"kind": "places", "places": [{"bars": {"from": 9, "to": 11}}, {"bars": {"from": 16, "to": 18}}]}],
             "sources": ["notes"], "missing": [], "parts": [], "facts": [], "terms": [], "actions": [
              {"kind": "playAll", "label": "All", "places": [{"bars": {"from": 9, "to": 11}}]},
              {"kind": "ask", "label": "Where else", "question": "place.sameHarmony"}]}
            """#
        let answer = try JSONDecoder().decode(AssistantAnswer.self, from: Data(json.utf8))
        XCTAssertEqual(answer.listed, [BarSpan(9, 11), BarSpan(16, 18)])
        XCTAssertEqual(answer.actions?.count, 2)
        guard case let .rows(rows, chords)? = answer.more.first else { return XCTFail("no rows") }
        XCTAssertTrue(chords)
        XCTAssertEqual(rows.map(\.bars.address), [BarSpan(2, 4)])
        XCTAssertEqual(try JSONDecoder().decode(AssistantAnswer.self, from: JSONEncoder().encode(answer)), answer)
    }

    func testAnAnswerHasItsPartsSourcesTableAndActions() throws {
        let compared = try answer("compared")
        XCTAssertEqual(compared.parts.map(\.source), [.reading, .knowledge])
        guard case let .table(table)? = compared.parts[0].blocks.first else { return XCTFail("a table") }
        XCTAssertEqual(table.columns.count, 3)
        XCTAssertTrue(table.rows.allSatisfy { $0.count == 3 })
        XCTAssertEqual(compared.compared, [AssistantAnswer.Draft(call: "call-1", index: 0)], "heard, not offered for acceptance")

        XCTAssertEqual(try answer("undetermined").parts.first?.undetermined, "chord")
        XCTAssertEqual(try answer("noComposer").missing, [.composer])
        XCTAssertEqual(try answer("offSubject").said, .offSubject)
        XCTAssertEqual(try answer("twoSources").sources, [.notes, .knowledge])
    }

    func testATapOpensTheFactOrTheTermTheAnswerCarries() throws {
        let what = try answer("whatIsThis")
        let words = what.parts.flatMap(\.blocks).flatMap { block -> [AssistantAnswer.Inline] in
            if case let .text(inlines) = block { inlines } else { [] }
        }
        let fact = try XCTUnwrap(words.first { $0.fact != nil })
        XCTAssertEqual(what.link(of: fact)?.title, fact.text)
        let place = try XCTUnwrap(words.first { $0.bars?.beats != nil })
        XCTAssertNil(what.link(of: place), "a place opens no card: its bars are in the words")
        XCTAssertEqual(place.bars?.address, BarSpan(0, 1, pickup: BarBeat(bar: 0, beat: 3)))

        let two = try answer("twoSources")
        let term = try XCTUnwrap(two.lead.first { $0.term != nil })
        XCTAssertEqual(two.link(of: term)?.kind, .term)
        XCTAssertEqual(two.link(of: term)?.title, term.text, "the answer's own words")
        XCTAssertNil(two.link(of: AssistantAnswer.Inline(text: "Am", fact: "chord.99.1")), "a fact the answer does not carry")
    }

    /// A later music-core may add a block, an action, a source or a field: the rest of the answer is still read.
    func testWhatThisIPadDoesNotKnowIsLeftOutAndTheRestStays() {
        let newer = reply(#"""
        "said": "later", "sources": ["notes", "stars"], "parts": [{"heading": "H", "source": "stars", "blocks": [
            {"kind": "score", "bars": 3}, {"kind": "text", "inlines": [{"text": "words", "colour": "red"}]}],
            "actions": [{"kind": "dance", "label": "?"}, {"kind": "play", "label": "Play 7–8", "bars": {"from": 7, "to": 8}}]}]
        """#)
        guard case let .answer(read)? = AssistantReply(newer) else { return XCTFail("read") }
        let answer = read.answer
        XCTAssertNil(answer.said)
        XCTAssertEqual(answer.sources, [.notes])
        XCTAssertEqual(answer.parts.first?.source, .reading, "an unknown source promises nothing")
        XCTAssertEqual(answer.parts.first?.blocks, [.text([AssistantAnswer.Inline(text: "words")])])
        XCTAssertEqual(answer.parts.first?.actions, [.play(label: "Play 7–8", bars: AssistantAnswer.Place(from: 7, to: 8))])
    }

    func testAReplyWithNoAnswerInItIsNone() {
        XCTAssertNil(AssistantReply(JSONValue.parse(#"{"kind": "answer", "text": "x"}"#)!))
    }
}
