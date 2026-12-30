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

    /// Decision record 0047 section 8: bar 2, of six quarters, was counted as bars 2 and 3 before 1.28. A conversation of then
    /// opens with its places on their music, once; one of now stays as it is.
    func testAConversationKeptBefore128NamesThePrintedBars() async throws {
        let fixture = await make()
        begun("Now?", in: fixture.conversations)
        let reply = #"""
            {"lead": [{"text": "bars 3–4.2", "bars": {"from": 3, "to": 4, "beats": {"to": 2}}}, {"text": " as in bar 3 of 3"}], "more": [], "sources": [],
             "missing": [], "facts": [], "terms": [], "parts": [{"heading": "", "source": "notes", "blocks": [],
             "actions": [{"kind": "play", "label": "Play bar 2", "bars": {"from": 2, "to": 2}}]}]}
            """#
        var old = AssistantChat(id: "old", started: Date(), updated: .distantPast, history: [.question("Then?", about: nil)])
        old.exchanges = [AssistantExchange(id: "e", question: "Then?", scope: "Bar 3", reply: try JSONDecoder().decode(AssistantAnswer.self, from: Data(reply.utf8)))]
        old.printedBars = nil
        fixture.store.keep([old], of: "p1")
        let parts = [(1, 1, 4), (2, 1, 4), (2, 5, 6), (3, 1, 4)].map { EarlierBars.Part(bar: $0.0, from: $0.1, to: $0.2) }
        let earlier = EarlierBars(first: 1, bars: parts)

        let opened = AssistantConversations(store: fixture.store)
        await opened.load(piece: "p1")
        XCTAssertNil(opened.chats.last?.printedBars, "the piece's bars are not known yet")
        await opened.load(piece: "p1") { earlier }
        await opened.load(piece: "p1") { earlier }

        let kept = await fixture.store.read("p1").list
        XCTAssertEqual(kept, opened.chats)
        let chat = try XCTUnwrap(kept.last)
        let answer = try XCTUnwrap(chat.exchanges.first?.reply)
        XCTAssertEqual(answer.lead.map(\.text), ["bars 2–3.2", " as in bar 3 of 3"])
        XCTAssertEqual(answer.lead[0].bars, AssistantAnswer.Place(from: 2, to: 3, beats: .init(from: 5, to: 2)))
        XCTAssertEqual(answer.parts[0].actions, [.play(label: "Play bar 2", bars: AssistantAnswer.Place(from: 2, to: 2, beats: .init(from: 1, to: 4)))])
        XCTAssertEqual(chat.history, [], "the model is told no number of then")
        XCTAssertEqual(kept.first?.history.count, 2)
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

    func testARowSaysWhenAndHowManyQuestions() {
        var chat = AssistantChat(id: "c1", started: Date(), updated: Date())
        chat.exchanges = (1...4).map { AssistantExchange(id: "e\($0)", question: "Why?", scope: "Bar 3") }
        XCTAssertTrue(PolkaAssistantChatRow.line(chat, UIText.of("ru")).hasSuffix(" · 4 вопроса"))
        XCTAssertTrue(PolkaAssistantChatRow.line(chat, UIText.of("en")).hasSuffix(" · 4 questions"))
    }

    /// B-132: «сегодня, 10:12 · 4 вопроса», «вчера · …», «12 декабря · …»; the year once it is another.
    func testARowSaysWhenTheConversationWentOnLast() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        func date(_ iso: String) throws -> Date { try XCTUnwrap(ISO8601DateFormatter().date(from: iso)) }
        let now = try date("2026-12-22T11:00:00Z")
        func when(_ iso: String, _ language: String = "ru") throws -> String? {
            let chat = AssistantChat(id: "a", started: now, updated: try date(iso))
            return PolkaAssistantChatRow.line(chat, now: now, calendar: calendar, UIText(language: language)).components(separatedBy: " · ").first
        }
        XCTAssertEqual(try when("2026-12-22T10:12:00Z"), "сегодня, 10:12")
        XCTAssertEqual(try when("2026-12-21T23:59:00Z"), "вчера")
        XCTAssertEqual(try when("2026-12-12T10:12:00Z"), "12 декабря")
        XCTAssertEqual(try when("2026-12-22T10:12:00Z", "en"), "today, 10:12")
        XCTAssertEqual(try when("2026-12-21T10:12:00Z", "en"), "yesterday")
        XCTAssertTrue(try XCTUnwrap(when("2025-12-12T10:12:00Z")).contains("2025"))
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
