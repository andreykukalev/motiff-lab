import XCTest

@testable import MotiffLab

/// The assistant in a draft (v1.2, ADR 0034 section 6, the plan's answer 7): a question about a place sends music-core's
/// `drafts.context` and runs the model's tools by `drafts.call`, after the assistant's one consent; what a tool proposes
/// is never applied: it is heard after (`drafts.proposal`), refused, or accepted by the player (`drafts.accept`), a step
/// of the draft its toast undoes. Over the music-core of the tests and a pretend API (`AssistantStub`), no network.
@MainActor
final class DraftAssistantTests: XCTestCase {
    /// Holds a check made to wait, to be let go by the test.
    private final class Gate {
        var waiting: CheckedContinuation<Void, Never>?
    }

    private var opened: [Int32] = []
    private var folder: URL?

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
        if let folder { try? FileManager.default.removeItem(at: folder) }
        AssistantStub.answers = [:]
        AssistantStub.turns = []
    }

    private func controller() -> AssistantController {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("assistant-\(UUID().uuidString)")
        self.folder = folder
        let defaults = UserDefaults(suiteName: "assistant-\(UUID().uuidString)")!
        return AssistantController(store: AssistantStore(files: ConversationFiles(folder: folder)), defaults: defaults)
    }

    private func stubbed() -> AssistantRelay {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [AssistantStub.self]
        return AssistantRelay(session: URLSession(configuration: configuration), request: { path in
            URLRequest(url: URL(string: "https://api.example.test/\(path)")!)
        })
    }

    /// The tool result music-core writes for `place.take` (tests/contracts/facade-answers/drafts.assistant.json).
    private let takeResult = JSONValue.parse(#"""
        {"tool": "place.take", "kind": "proposeDraft", "ok": true, "drafts": [{"tool": "place.take", "applied": false,
         "title": "Take technique 1", "explanation": "Into ① from Notes 5–8: technique 1, simplification.", "draft": "d_0001",
         "place": "pl_0001", "structure": false, "steps": [{"kind": "take", "technique": {"kind": "simplify", "bars": [4]}}]}]}
        """#)!

    func testAStepProposedInAPlaceKeepsTheCallThatMakesItAgain() throws {
        let arguments = JSONValue.object(["techniques": .array([.int(1)]), "bar": .null])
        let chat = AssistantChat(id: "c1", started: Date(), updated: Date(), role: AssistantDraftPlace.role)
            .asking("Assemble the place")
            .called([AssistantToolCall(id: "t1", name: "place.take", arguments: arguments)])
            .resulted([AssistantToolOutcome(id: "t1", name: "place.take", content: takeResult)])
            .answered("Take it [[technique.1]]")
        let proposal = try XCTUnwrap(AssistantPlaceProposal.offers(in: chat).first)
        XCTAssertEqual(proposal.tool, "place.take")
        XCTAssertEqual(proposal.parameters, arguments)
        XCTAssertEqual(proposal.role, "placeAssembler", "music-core checks the call against the turn's role again")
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
        let mentor = AssistantChat(id: "c2", started: Date(), updated: Date(), role: "mentor").asking("Why?").answered("Because")
        XCTAssertEqual(AssistantPlaceProposal.offers(in: mentor), [], "no tool call, no proposal")
    }

    private let allowed = (200, Data(#"{"configured": true, "allowed": true, "pro": true, "left": 5}"#.utf8))

    /// Review round 2 (v1.4): a panel question on its way when the screen is made again (another score loads) is dropped:
    /// nothing joins the piece's conversations, and nothing is left busy; a question asked on the new screen is kept.
    func testAPanelQuestionFromTheScreenBeforeIsDropped() async throws {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        opened.append(piece.id)
        let assistant = controller()
        await assistant.consent.refresh()
        await assistant.consent.agree()
        assistant.load(piece: "p_screens", score: ScoreController())
        let ask = AssistantAsk(piece: piece.id, selection: nil, wholePiece: true, scope: "The whole piece", language: "en", role: "mentor", relay: stubbed())
        AssistantStub.answers = ["status": allowed, "turn": (200, Data(#"{"kind": "answer", "text": "It is in A minor", "fallback": false}"#.utf8))]
        AssistantStub.holdTurn = true
        defer { AssistantStub.holdTurn = false }
        let before = Task { await assistant.ask("Before", about: ask) }
        for _ in 0..<500 where !AssistantStub.inTurn { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(AssistantStub.inTurn, "the question is on its way")
        XCTAssertTrue(assistant.busy)

        let next = ScoreController()
        assistant.load(piece: "p_screens", score: next)
        AssistantStub.holdTurn = false
        AssistantStub.release.signal()
        await before.value
        XCTAssertEqual(assistant.chats, [], "asked on the screen before: nothing joins the conversations")
        XCTAssertFalse(assistant.busy)
        XCTAssertNil(assistant.pending)
        XCTAssertEqual(assistant.phase, .idle)

        await assistant.ask("After", about: ask)
        let questions = assistant.current?.exchanges.map(\.question)
        XCTAssertEqual(questions, ["After"], "a question on the new screen is kept")
        let answered = assistant.current?.exchanges.first?.note
        XCTAssertNil(answered, "and answered")
    }

    /// «Принять» while another step of the draft is on its way (v1.4, i-3): held, not sent, the proposal as it was and no
    /// problem told; the other step undone after, so the proposal is taken as before.
    private func acceptIsHeldWhileAStepIsOnItsWay(_ proposal: AssistantPlaceProposal, _ assistant: AssistantController, _ sources: SourcesController, place: DraftViewAnswer.Place, draft: String) async {
        let other = Task { await sources.takeSure(place, of: draft) }
        for _ in 0..<1000 where !sources.stepping { await Task.yield() }
        XCTAssertTrue(sources.stepping, "a step on its way")
        let held = await assistant.accept(proposal) {
            await sources.acceptProposal(proposal.callFields, of: proposal.draft, words: proposal.words)
        }
        XCTAssertFalse(held)
        XCTAssertEqual(assistant.inDraft?.exchange?.proposals?.first?.state, .proposed, "not sent: still proposed")
        XCTAssertNil(assistant.inDraft?.exchange?.proposals?.first?.problem, "and no «уже не подходит»")
        if await other.value { await sources.undo() }
    }
}
