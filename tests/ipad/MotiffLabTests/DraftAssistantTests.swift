import XCTest

@testable import MotiffLab

/// The assistant in a draft (v1.2, ADR 0034 section 6): its conversation belongs to the place it is open on, and a step
/// a tool proposes there is never applied, but kept with the call that makes it again on the player's «Принять».
@MainActor
final class DraftAssistantTests: XCTestCase {
    /// The tool result music-core writes for `place.take` (tests/contracts/facade-answers/drafts.assistant.json).
    private let takeResult = JSONValue.parse(#"""
        {"tool": "place.take", "kind": "proposeDraft", "ok": true, "drafts": [{"tool": "place.take", "applied": false,
         "title": "Take technique 1", "explanation": "Into ① from Notes 5–8: technique 1, simplification.", "draft": "d_0001",
         "place": "pl_0001", "structure": false, "steps": [{"kind": "take", "technique": {"kind": "simplify", "bars": [4]}}]}]}
        """#)!

    func off_testAStepProposedInAPlaceKeepsTheCallThatMakesItAgain() throws {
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

    private let place = AssistantDraftPlace(draft: "d_0001", place: "pl_0001", label: "① Notes 1–4")

    /// The assistant open on `place`, its consent given.
    private func open() async -> AssistantDraftTalk {
        let consent = AssistantConsent(defaults: UserDefaults(suiteName: "assistant-\(UUID().uuidString)")!)
        await consent.refresh()
        await consent.agree()
        let talk = AssistantDraftTalk(consent: consent)
        talk.open(on: place)
        return talk
    }

    func off_testAQuestionWithNoAnswerIsTakenBackToBeAskedAgain() async throws {
        let talk = await open()
        let ask = AssistantAsk(piece: 0, selection: nil, wholePiece: false, scope: place.label, language: "en", relay: AssistantFixture.signedOut, place: place)
        await talk.ask("Which one?", about: ask)
        let failed = try XCTUnwrap(talk.talk?.exchange)
        XCTAssertEqual(failed.note, "mentor.signIn")
        XCTAssertFalse(talk.busy)
        XCTAssertNil(talk.talk?.asking)
        XCTAssertEqual(talk.takeBack(failed), "Which one?")
        XCTAssertNil(talk.takeBack(failed), "only once")
        XCTAssertNil(talk.talk?.exchange)
    }

    /// The question typed there stays while the assistant is open on that place, and goes with it.
    func off_testWhatIsTypedAndTheConversationGoWithThePlace() async {
        let talk = await open()
        talk.keepUnsent("Which")
        talk.open(on: place)
        XCTAssertEqual(talk.unsent, "Which", "the same place")
        talk.close(unlessOffered: [place])
        XCTAssertNotNil(talk.talk)
        var moved = place
        moved.basis = ["v2"]
        talk.close(unlessOffered: [moved])
        XCTAssertNil(talk.talk, "the place as it was is no longer offered")
        XCTAssertEqual(talk.unsent, "")
    }
}
