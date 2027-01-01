import XCTest
@testable import MotiffLab

/// «Написать нам» from the first word to the letter (MSG-10…MSG-17), over a pretend API and a folder of its own.
@MainActor
final class FeedbackFormTests: XCTestCase {
    private static let api = "POST https://api.example.test/feedback"
    private static let picture = Data([0xFF, 0xD8, 0xFF, 0x01])
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent("feedback-\(UUID().uuidString)")
    private let settings = FeedbackOrigin(screen: "Настройки")

    private struct App {
        let form: FeedbackForm
        let outbox: FeedbackOutbox
    }

    override func tearDown() async throws {
        StubAPI.reset()
        try? FileManager.default.removeItem(at: folder)
    }

    /// The app as it starts over what lies on the iPad.
    private func started() -> App {
        let store = FeedbackStore(folder: folder)
        let sender = FeedbackSender(session: StubAPI.session(), address: { URL(string: "https://api.example.test/feedback") })
        let outbox = FeedbackOutbox(store: store, sender: sender)
        return App(form: FeedbackForm(store: store, outbox: outbox, facts: { FeedbackDraftTests.facts }), outbox: outbox)
    }

    private func answers(_ status: Int, _ body: String = "{}", after delay: TimeInterval = 0) {
        StubAPI.reset([Self.api: StubAPI.Answer(status: status, body: Data(body.utf8), delay: delay)])
    }

    private func write(_ words: String, email: String = "", in app: App) async {
        await app.form.open(from: settings, picture: Self.picture)
        app.form.change { ($0.words, $0.email) = (words, email) }
    }

    /// Waits until the form is in the middle of sending.
    private func untilSending(_ app: App) async throws {
        while app.form.phase != .sending || StubAPI.requests.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
    }

    func testSentTellsWhereTheAnswerComes() async throws {
        answers(202)
        let app = started()
        await write("Спасибо", email: "anna@example.com", in: app)
        await app.form.send()
        XCTAssertEqual(app.form.phase, .sent(answerTo: "anna@example.com"))
        XCTAssertEqual(app.outbox.waiting, [])
        let sent = try JSONDecoder().decode(FeedbackMessage.self, from: try XCTUnwrap(StubAPI.bodies.first))
        XCTAssertEqual(sent.text, "Спасибо")
        XCTAssertNil(sent.screenshot, "the picture was not added")
        XCTAssertNil(StubAPI.requests.first?.value(forHTTPHeaderField: "Authorization"), "whose it is, nobody is told")
        let closed = await app.form.close()
        XCTAssertFalse(closed)
        await app.form.open(from: settings)
        XCTAssertEqual(app.form.draft?.words, "", "what was sent is no draft")
    }

    /// The server did not answer: the form as it was, and the same message again (MSG-13).
    func testAServerThatDoesNotAnswerLeavesTheForm() async {
        answers(502, #"{"code":"mail"}"#)
        let app = started()
        await write("Пропала левая рука", in: app)
        await app.form.send()
        XCTAssertEqual(app.form.phase, .failed)
        XCTAssertEqual(app.form.draft?.words, "Пропала левая рука")
        await app.outbox.refresh()
        XCTAssertEqual(app.outbox.waiting, [], "it is in the form and goes only by the musician's word")
        await app.form.send()
        XCTAssertEqual(StubAPI.bodies.count, 2)
        XCTAssertEqual(StubAPI.bodies.first, StubAPI.bodies.last, "the server knows the same message by the same bytes")
    }

    /// No network: nothing to do, the message goes by itself when it is back, also after the app was closed (MSG-14, MSG-15).
    func testWithNoNetworkTheMessageWaitsAndGoesByItself() async {
        StubAPI.reset()
        let app = started()
        await write("Пожелание", in: app)
        await app.form.send()
        XCTAssertEqual(app.form.phase, .waiting)
        XCTAssertEqual(app.outbox.waiting.map(\.text), ["Пожелание"])

        let later = started()
        await later.outbox.sendWaiting()
        XCTAssertEqual(later.outbox.waiting.map(\.text), ["Пожелание"], "still no network")
        answers(202)
        await later.outbox.sendWaiting()
        XCTAssertEqual(later.outbox.waiting, [])
        await later.outbox.sendWaiting()
        XCTAssertEqual(StubAPI.requests.count, 1, "gone once")
    }

    func testAWaitingMessageCanBeDeleted() async {
        StubAPI.reset()
        let app = started()
        for words in ["Первое", "Второе"] {
            await write(words, in: app)
            await app.form.send()
            _ = await app.form.close()
        }
        XCTAssertEqual(app.outbox.waiting.map(\.text), ["Первое", "Второе"])
        await app.outbox.remove(app.outbox.waiting[0].id)
        answers(202)
        await app.outbox.sendWaiting()
        XCTAssertEqual(StubAPI.bodies.count, 1)
        XCTAssertTrue(String(decoding: StubAPI.bodies[0], as: UTF8.self).contains("Второе"))
    }

    /// The window closed while the message goes (MSG-10): a server that does not answer then loses nothing, the message waits.
    func testTheWindowMayBeClosedWhileItGoes() async throws {
        answers(502, after: 0.3)
        let app = started()
        await write("Пропала левая рука", in: app)
        let sending = Task { await app.form.send() }
        try await untilSending(app)
        let kept = await app.form.close()
        XCTAssertFalse(kept, "it goes, so there is no draft to tell of")
        await sending.value
        XCTAssertEqual(app.outbox.waiting.map(\.text), ["Пропала левая рука"])
        await app.form.open(from: settings)
        XCTAssertEqual(app.form.draft?.words, "")
    }

    /// The network comes back while the form is still sending: the message is not sent twice at once.
    func testWhatTheFormSendsTheOutboxLeavesAlone() async throws {
        answers(202, after: 0.3)
        let app = started()
        await write("Спасибо", in: app)
        let sending = Task { await app.form.send() }
        try await untilSending(app)
        await app.outbox.sendWaiting()
        await sending.value
        XCTAssertEqual(StubAPI.requests.count, 1)
    }

    /// The app ended while the message went: it waits, and the draft does not ask to be sent again.
    func testAnAppEndedWhileSendingKeepsOneMessage() async throws {
        let store = FeedbackStore(folder: folder)
        var draft = FeedbackDraft(from: settings, facts: FeedbackDraftTests.facts)
        draft.words = "Спасибо"
        await store.keep(draft, picture: nil)
        let added = await store.add(draft.id, body: try draft.message(picture: nil).body())
        XCTAssertTrue(added)
        let app = started()
        await app.form.open(from: settings)
        XCTAssertEqual(app.form.draft?.words, "")
        await app.outbox.refresh()
        XCTAssertEqual(app.outbox.waiting.map(\.text), ["Спасибо"])
    }

    /// The server cannot answer to the address: the text stays and the field says so, until the address changes (MSG-09).
    func testAnAddressTheServerRefuses() async {
        answers(400, #"{"code":"email"}"#)
        let app = started()
        await write("Спасибо", email: "anna@example.com", in: app)
        await app.form.send()
        XCTAssertEqual(app.form.phase, .writing)
        XCTAssertEqual(app.form.address, .wrong)
        XCTAssertFalse(app.form.maySend)
        app.form.change { $0.email = "" }
        XCTAssertTrue(app.form.maySend)
    }

    /// Closed unfinished: the draft is kept, opens from another screen as it was begun, and «Начать заново» erases it (MSG-16, MSG-17).
    func testADraftIsKeptAndOpensAnywhere() async {
        let app = started()
        await write("После распознавания проп", in: app)
        let kept = await app.form.close()
        XCTAssertTrue(kept)
        XCTAssertNil(app.form.draft)

        let later = started()
        await later.form.open(from: FeedbackDraftTests.assistant, picture: Data([2]))
        XCTAssertTrue(later.form.isReturned)
        XCTAssertEqual(later.form.draft?.words, "После распознавания проп")
        XCTAssertEqual(later.form.draft?.origin, settings)
        XCTAssertEqual(later.form.picture, Self.picture)
        await later.form.startOver()
        XCTAssertFalse(later.form.isReturned)
        XCTAssertEqual(later.form.draft?.origin, FeedbackDraftTests.assistant)
        XCTAssertEqual(later.form.picture, Data([2]))
        let again = await later.form.close()
        XCTAssertFalse(again, "nothing was written anew")
        let afresh = started()
        await afresh.form.open(from: settings)
        XCTAssertFalse(afresh.form.isReturned)
    }

    /// What is written is kept while the form is still open, for an app that iPadOS ends.
    func testWordsAreKeptSoonAfterTheyAreWritten() async throws {
        let app = started()
        await write("Пожелание", in: app)
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(app.form.phase, .writing)
        let later = started()
        await later.form.open(from: settings)
        XCTAssertEqual(later.form.draft?.words, "Пожелание")
    }
}
