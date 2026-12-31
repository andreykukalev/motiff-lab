import XCTest

@testable import MotiffLab

/// A step the assistant proposes in a draft (v1.2, ADR 0034 section 6) is never applied, but kept with the call that makes it again on the
/// player's «Принять».
@MainActor
final class DraftAssistantTests: XCTestCase {
    /// The tool result music-core writes for `place.take` (tests/contracts/facade-answers/drafts.assistant.json).
    private let takeResult = JSONValue.parse(#"""
        {"tool": "place.take", "kind": "proposeDraft", "ok": true, "drafts": [{"tool": "place.take", "applied": false,
         "title": "Take technique 1", "explanation": "Into ① from Notes 5–8: technique 1, simplification.", "draft": "d_0001",
         "place": "pl_0001", "structure": false, "steps": [{"kind": "take", "technique": {"kind": "simplify", "bars": [4]}}]}]}
        """#)!

    func testAStepProposedInAPlaceKeepsTheCallThatMakesItAgain() throws {
        let arguments = JSONValue.object(["techniques": .array([.int(1)]), "bar": .null])
        let chat = AssistantChat(id: "c1", started: Date(), updated: Date())
            .asking("Assemble the place")
            .called([AssistantToolCall(id: "t1", name: "place.take", arguments: arguments)])
            .resulted([AssistantToolOutcome(id: "t1", name: "place.take", content: takeResult)])
            .answered("Take it [[technique.1]]")
        let proposal = try XCTUnwrap(AssistantPlaceProposal.offers(in: chat).first)
        XCTAssertEqual(proposal.tool, "place.take")
        XCTAssertEqual(proposal.parameters, arguments)
        XCTAssertEqual(proposal.draft, "d_0001")
        XCTAssertEqual(proposal.place, "pl_0001")
        XCTAssertEqual(proposal.title, "Take technique 1")
        XCTAssertFalse(proposal.structure)
        XCTAssertEqual(proposal.state, .proposed, "never applied by itself")
        XCTAssertEqual(proposal.words, "Take technique 1")
        XCTAssertEqual(proposal.callFields["tool"] as? String, "place.take")
        XCTAssertEqual(proposal.callFields["place"] as? String, "pl_0001")
        XCTAssertEqual((proposal.callFields["parameters"] as? [String: Any])?["techniques"] as? [Int], [1])
        XCTAssertEqual(AssistantDraftOffer.offers(in: chat), [], "a step in a draft is no draft of the notes")
        let mentor = AssistantChat(id: "c2", started: Date(), updated: Date()).asking("Why?").answered("Because")
        XCTAssertEqual(AssistantPlaceProposal.offers(in: mentor), [], "no tool call, no proposal")
    }
}
