import XCTest

@testable import MotiffLab

/// The conversations of a piece (brief 4.14.5; canvas B-132): kept on the iPad until the musician deletes them, renamed,
/// deleted and put back; and the decision on a draft kept with its conversation.
@MainActor
final class AssistantConversationsTests: XCTestCase {
    private var made: [AssistantFixture] = []

    override func tearDown() async throws {
        for fixture in made { fixture.remove() }
        made = []
    }

    private func make() async -> AssistantFixture {
        let fixture = await AssistantFixture.opened(consent: false)
        made.append(fixture)
        return fixture
    }

    /// A new conversation begun with `question`, answered; its id.
    @discardableResult
    private func begun(_ question: String, in conversations: AssistantConversations) -> String {
        conversations.startNew()
        let chat = conversations.asking()
        conversations.join(AssistantExchange(id: UUID().uuidString, question: question, scope: "Bar 3"), to: chat, answer: "Because")
        return chat.id
    }

    func testTheyAreKeptByPieceAndTheNewestOpens() async {
        let fixture = await make()
        begun("First?", in: fixture.conversations)
        begun("Second?", in: fixture.conversations)
        XCTAssertEqual(fixture.conversations.chats.map(\.title), ["Second?", "First?"], "the newest first")
        let kept = await fixture.store.read("p1").list
        XCTAssertEqual(kept.map(\.title), ["Second?", "First?"])
        let again = AssistantConversations(store: fixture.store)
        await again.load(piece: "p1")
        XCTAssertEqual(again.current?.title, "Second?")
        let other = AssistantConversations(store: fixture.store)
        await other.load(piece: "p2")
        XCTAssertEqual(other.chats, [], "another piece has its own")
    }

    /// The panel opened again reads them anew: the one open, or a new one, stays.
    func testThePanelOpenedAgainStaysWhereItWas() async {
        let fixture = await make()
        let conversations = fixture.conversations
        let first = begun("First?", in: conversations)
        begun("Second?", in: conversations)
        conversations.open(first)
        await conversations.load(piece: "p1")
        XCTAssertEqual(conversations.currentId, first)
        conversations.startNew()
        await conversations.load(piece: "p1")
        XCTAssertNil(conversations.currentId)
        conversations.open("gone")
        XCTAssertNil(conversations.currentId, "only one that is there opens")
        XCTAssertEqual(conversations.chats.count, 2)
    }

    func testAPieceNotSavedHasItsConversationsWhileItIsOpen() async {
        let fixture = AssistantFixture()
        made.append(fixture)
        await fixture.conversations.load(piece: nil)
        begun("Why?", in: fixture.conversations)
        await fixture.conversations.load(piece: nil)
        XCTAssertEqual(fixture.conversations.current?.title, "Why?")
    }

    func testARenamedConversationKeepsItsNameAndAnEmptyOneGivesTheQuestionBack() async {
        let fixture = await make()
        let id = begun("Why?", in: fixture.conversations)
        fixture.conversations.rename(id, "  The opening ")
        XCTAssertEqual(fixture.conversations.current?.title, "The opening")
        let kept = await fixture.store.read("p1").list
        XCTAssertEqual(kept.first?.title, "The opening")
        fixture.conversations.rename(id, " ")
        XCTAssertEqual(fixture.conversations.current?.title, "Why?")
    }

    func testADeletedConversationIsPutBackAsItWas() async {
        let fixture = await make()
        let conversations = fixture.conversations
        let first = begun("First?", in: conversations)
        let second = begun("Second?", in: conversations)
        let before = conversations.chats
        conversations.delete(second)
        XCTAssertNil(conversations.currentId, "the one open was deleted: a new one stands there")
        let left = await fixture.store.read("p1").list
        XCTAssertEqual(left.map(\.id), [first])
        conversations.putBack()
        XCTAssertEqual(conversations.chats, before)
        XCTAssertEqual(conversations.currentId, second)
        let kept = await fixture.store.read("p1").list
        XCTAssertEqual(kept.map(\.id), [second, first])

        conversations.delete(second)
        conversations.open(first)
        conversations.putBack()
        XCTAssertEqual(conversations.currentId, first, "another opened since stays open")
        conversations.delete(second)
        conversations.putBack()
        conversations.putBack()
        XCTAssertEqual(conversations.chats.count, 2, "put back once")
    }

    /// E-assistant-7: a damaged file is said, and a new conversation is kept beside it.
    func testADamagedFileIsSaidAndANewConversationIsKept() async throws {
        let fixture = AssistantFixture()
        made.append(fixture)
        try FileManager.default.createDirectory(at: fixture.folder, withIntermediateDirectories: true)
        try Data("[{".utf8).write(to: fixture.store.files.file(of: "p1"))
        await fixture.conversations.load(piece: "p1")
        XCTAssertEqual(fixture.conversations.unread, "padAssistant.chats.damaged")
        for language in ["en", "ru"] {
            for key in ["padAssistant.chats.damaged", "padAssistant.chats.unreadable"] { XCTAssertNotEqual(UIText.of(language)[key], key) }
        }
        begun("Why?", in: fixture.conversations)
        await fixture.conversations.load(piece: "p1")
        XCTAssertNil(fixture.conversations.unread, "the new one is read")
        XCTAssertEqual(fixture.conversations.current?.title, "Why?")
    }

    /// An answer that comes after its conversation was deleted, or its question taken back, brings neither back.
    func testALateAnswerJoinsOnlyTheQuestionStillThere() async {
        let fixture = await make()
        let conversations = fixture.conversations
        let chat = conversations.asking()
        var waiting = AssistantExchange(id: "e1", question: "Why?", scope: "Bar 3")
        waiting.note = RelayProblem.closed.note
        conversations.join(waiting, to: chat, answer: nil)
        conversations.delete(chat.id)
        conversations.arrived(AssistantExchange(id: "e1", question: "Why?", scope: "Bar 3"), in: chat, answer: "Because")
        XCTAssertEqual(conversations.chats, [])
        let kept = await fixture.store.read("p1").list
        XCTAssertEqual(kept, [])
    }

    /// Of two panels over one file, one that has not read the answer yet cannot take it off the file (E-assistant-13).
    func testTakingAQuestionBackLeavesAnAnswerKeptMeanwhile() async {
        let fixture = await make()
        var waiting = AssistantExchange(id: "e1", question: "Why?", scope: "Bar 3")
        waiting.note = RelayProblem.closed.note
        let chat = fixture.conversations.asking()
        fixture.conversations.join(waiting, to: chat, answer: nil)
        let stale = AssistantConversations(store: fixture.store)
        await stale.load(piece: "p1")
        fixture.conversations.arrived(AssistantExchange(id: "e1", question: "Why?", scope: "Bar 3"), in: chat, answer: "Because")
        XCTAssertTrue(stale.takeBack(waiting))
        let kept = await fixture.store.read("p1").list
        XCTAssertEqual(kept.first?.exchanges.map(\.id), ["e1"])
        XCTAssertFalse(fixture.conversations.takeBack(waiting), "answered here already")
    }

    func testARowSaysWhenAndHowManyQuestions() {
        var chat = AssistantChat(id: "c1", started: Date(), updated: Date())
        chat.exchanges = (1...4).map { AssistantExchange(id: "e\($0)", question: "Why?", scope: "Bar 3") }
        XCTAssertTrue(PolkaAssistantChatRow.line(chat, UIText.of("ru")).hasSuffix(" · 4 вопроса"))
        XCTAssertTrue(PolkaAssistantChatRow.line(chat, UIText.of("en")).hasSuffix(" · 4 questions"))
    }

    // MARK: - Drafts of the notes

    private func offer(_ id: String) -> AssistantDraftOffer {
        let note = AssistantDraftOffer.Values(pitch: "E5", bar: 3, at: "1/4", length: "1/8")
        return AssistantDraftOffer(id: id, tool: "notes.remove", parameters: .object([:]), index: 0, explanation: "One note fewer.",
                                   edits: [AssistantDraftOffer.Edit(kind: "remove", address: "3.R.2", before: note)], flags: [])
    }

    func testADraftsDecisionIsKeptWithItsConversation() async {
        let fixture = await make()
        let conversations = fixture.conversations
        var exchange = AssistantExchange(id: "e1", question: "Take out the repeated note", scope: "Bars 3–4")
        exchange.drafts = [offer("a"), offer("b")]
        conversations.join(exchange, to: conversations.asking(), answer: "Here")
        var refusal: String? = "No bar 99."
        let drafts = AssistantNoteDrafts(conversations: conversations, corrections: .init(accept: { _ in refusal }, undo: { _ in nil }))
        func states() -> [AssistantDraftOffer.Decision]? { conversations.current?.exchanges.first?.drafts?.map(\.state) }

        let refused = await drafts.accept(offer("a"))
        XCTAssertFalse(refused)
        XCTAssertEqual(conversations.current?.exchanges.first?.drafts?.first?.problem, "No bar 99.")
        XCTAssertEqual(states(), [.proposed, .proposed])
        refusal = nil
        let accepted = await drafts.accept(offer("a"))
        XCTAssertTrue(accepted)
        XCTAssertEqual(states(), [.accepted, .cancelled], "one draft of a question is accepted")
        await drafts.undo(offer("a"))
        XCTAssertEqual(states(), [.proposed, .cancelled])
        drafts.cancel(offer("a"))
        let kept = await fixture.store.read("p1").list
        XCTAssertEqual(kept.first?.exchanges.first?.drafts?.first?.state, .cancelled)
    }
}
