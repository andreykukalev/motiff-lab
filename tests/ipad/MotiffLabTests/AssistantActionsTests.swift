import XCTest

@testable import MotiffLab

/// The drafts a question's tool calls made (#582 item 17.3; brief 4.14.4): kept with the call that makes them again on
/// Accept, or, where an answer only compares one with the notes, to be heard.
@MainActor
final class AssistantActionsTests: XCTestCase {
    private let draftsResult = JSONValue.parse(#"""
    {"tool": "notes.remove", "kind": "draft", "ok": true, "drafts": [
      {"tool": "notes.remove", "applied": false, "explanation": "Nothing", "edits": [], "keep": {}, "flags": []},
      {"tool": "notes.remove", "applied": false, "title": "Remove the repeated E5", "explanation": "One note fewer in bar 3.",
       "edits": [{"kind": "remove", "address": "3.R.2", "before": {"pitch": "E5", "bar": 3, "at": "1/4", "length": "1/8", "velocity": 64}},
                 {"kind": "change", "address": "4.R.1", "before": {"pitch": "E5", "bar": 4, "at": "0", "length": "1/8", "velocity": 64},
                  "after": {"pitch": "F5", "bar": 4, "at": "0", "length": "1/8", "velocity": 64}}],
       "keep": {"contour": "kept"}, "flags": ["A hand spans more than a tenth."]}]}
    """#)!

    private func answered() -> AssistantChat {
        let call = AssistantToolCall(id: "t1", name: "notes.remove", arguments: .object(["address": .string("3.R.2")]))
        return AssistantChat(id: "c1", started: Date(timeIntervalSince1970: 0), updated: Date(timeIntervalSince1970: 0))
            .asking("Take out the repeated note")
            .called([call])
            .resulted([AssistantToolOutcome(id: "t1", name: "notes.remove", content: draftsResult)])
            .answered("Here is a draft [[key]]")
    }

    func off_testTheQuestionsDraftsKeepTheCallThatMakesThemAgain() throws {
        let offers = AssistantDraftOffer.offers(in: answered())
        XCTAssertEqual(offers.count, 1, "a draft that changes nothing is left out")
        let draft = try XCTUnwrap(offers.first)
        XCTAssertEqual(draft.tool, "notes.remove")
        XCTAssertEqual(draft.parameters, .object(["address": .string("3.R.2")]))
        XCTAssertEqual(draft.index, 1, "its place among the call's drafts, as music-core makes them again")
        XCTAssertEqual(draft.title, "Remove the repeated E5")
        XCTAssertEqual(draft.flags, ["A hand spans more than a tenth."])
        XCTAssertEqual(draft.firstBar, 3)
        XCTAssertEqual(draft.lastBar, 4)
        XCTAssertEqual(draft.state, .proposed)
        XCTAssertEqual(draft.acceptRequest, .object([
            "bar": .int(3), "tool": .string("notes.remove"), "parameters": .object(["address": .string("3.R.2")]), "index": .int(1),
        ]))
        let mentor = AssistantChat(id: "c2", started: Date(), updated: Date()).asking("Why?").answered("Because")
        XCTAssertEqual(AssistantDraftOffer.offers(in: mentor), [], "no tool call, no draft")
        let compared = AssistantAnswer.Draft(call: "t1", index: 1)
        XCTAssertEqual(AssistantDraftOffer.offers(in: answered(), compared: [compared]), [], "one the answer only compares is not offered")
    }

    /// A draft an answer only compares is kept with its call, and `playback` sounds the notes with it in place, applying
    /// nothing: the request as music-core reads it.
    func off_testAComparedDraftIsHeardFromTheCallThatMadeIt() async throws {
        let shape = #"{"lead": [], "more": [], "sources": [], "missing": [], "facts": [], "terms": [], "parts": [{"heading": "H", "source": "reading", "blocks": [], "actions": [{"kind": "compare", "label": "Play both", "bars": {"from": 1, "to": 1}, "draft": {"call": "t1", "index": 0}}]}]}"#
        let answer = try JSONDecoder().decode(AssistantAnswer.self, from: Data(shape.utf8))
        let removing = #"{"bars": {"from": 1, "to": 1}, "edits": [{"kind": "remove", "address": "1.R.1", "bar": null, "hand": null, "start": null, "length": null, "pitch": null, "velocity": null}]}"#
        let call = AssistantToolCall(id: "t1", name: "notes.edit", arguments: try XCTUnwrap(JSONValue.parse(removing)))
        let chat = AssistantChat(id: "c1", started: Date(), updated: Date()).asking("What if it were gone?").called([call])
            .resulted([AssistantToolOutcome(id: "t1", name: "notes.edit", content: draftsResult)])
        let heard = AssistantComparedDraft.of(answer, in: chat)
        XCTAssertEqual(heard, [AssistantComparedDraft(draft: AssistantAnswer.Draft(call: "t1", index: 0), tool: "notes.edit", parameters: call.arguments)])

        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { MusicCore.close(piece: piece.id) }
        let core = PieceCore(piece: piece.id)
        let written = await core.playback().value?.notes.count
        let request = try XCTUnwrap(heard.first).playback(semitones: 0)
        let drafted = await core.playback(request).value?.notes.count
        XCTAssertEqual(drafted, try XCTUnwrap(written) - 1)
        let after = await core.playback().value?.notes.count
        XCTAssertEqual(after, written, "nothing is applied")
    }
}
