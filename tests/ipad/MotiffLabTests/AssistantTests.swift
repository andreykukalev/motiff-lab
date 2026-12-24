import XCTest

@testable import MotiffLab

/// The model-backed assistant on the iPad (#582 item 17): the turn format the device keeps and sends, the relay's answers,
/// one question's turns with the model's tool calls run on the device, and the conversations kept by piece.
final class AssistantTests: XCTestCase {
    private let context = JSONValue.parse(#"""
    {"digest": {"scope": "selection", "bars": {"from": 3, "to": 4}, "ids": ["key", "bars.3"],
     "items": [{"id": "key", "kind": "key", "text": "A minor", "certainty": "inferred"},
               {"id": "bars.3", "kind": "check", "text": "Bar 3 is to check", "bars": {"from": 3, "to": 3}}]}}
    """#)!

    private func chat() -> AssistantChat {
        AssistantChat(id: "c1", started: Date(timeIntervalSince1970: 0), updated: Date(timeIntervalSince1970: 0))
    }

    /// An answer of one paragraph.
    private func answer(_ words: String) -> AssistantAnswer {
        AssistantAnswer(lead: [AssistantAnswer.Inline(text: words)], more: [], sources: [.reading], missing: [], parts: [], facts: [], terms: [])
    }

    func off_testJSONKeepsIntegers() {
        let value = JSONValue.parse(#"{"onset": 1920, "ratio": 0.5, "on": true, "list": [1, "a", null]}"#)!
        XCTAssertEqual(value["onset"], .int(1920))
        XCTAssertEqual(value["ratio"], .double(0.5))
        XCTAssertEqual(value["on"], .bool(true))
        XCTAssertEqual(JSONValue.parse(value.text), value)
        XCTAssertTrue(value.text.contains("\"onset\":1920"), "an integer stays an integer for music-core")
    }

    func off_testTheTurnIsFormatTwoAndLeavesOutTheOldestExchangesBeyondForty() {
        var long = chat()
        for index in 0..<25 { long = long.asking("Q\(index)").answered("A\(index) [[key]]") }
        long = long.asking("Last")
        let turn = long.request(language: "ru", context: context, consent: AssistantAgreement(version: "2.0"))
        XCTAssertEqual(turn["version"], .int(2))
        XCTAssertEqual(turn["consent"], .object(["version": .string("2.0"), "provider": .null]), "the consent it goes under")
        XCTAssertEqual(turn["language"], .string("ru"))
        XCTAssertEqual(turn["context"], context)
        let history = turn["history"]?.items ?? []
        XCTAssertLessThanOrEqual(history.count, AssistantChat.maxEntries)
        XCTAssertEqual(history.first?["kind"], .string("question"), "it starts on a question")
        XCTAssertEqual(history.last?["text"], .string("Last"))
        XCTAssertNil(history.first?["calls"], "no empty fields are sent")
        XCTAssertEqual(turn["leftOut"], .int(6), "the model is told how many questions went")
        XCTAssertNil(chat().asking("Why?").request(language: "ru", context: context, consent: AssistantAgreement(version: "2.0"))["leftOut"])
    }

    /// ADR 0045 section 2: an earlier question goes as its words, what it was asked about and its answer; its tools read the
    /// piece as it was then, so neither their calls nor their results go again.
    func off_testAnEarlierQuestionGoesWithoutItsToolCalls() throws {
        let call = AssistantToolCall(id: "c1", name: "notes.list", arguments: .object([:]))
        let next = chat().asking("What is in bar 3?", about: "Phrase 1").called([call])
            .resulted([AssistantToolOutcome(id: "c1", name: "notes.list", content: .object([:]))]).answered("Four notes [[key]]")
            .asking("And after it?", about: String(repeating: "x", count: 300))
        XCTAssertEqual(next.history.map(\.kind), [.question, .answer, .question])
        XCTAssertEqual(next.history.first?.about, "Phrase 1")
        XCTAssertEqual(next.history.last?.about?.count, AssistantEntry.longestAbout, "no longer than a turn takes")
        let kept = try JSONDecoder().decode([AssistantEntry].self, from: Data(#"[{"kind": "question", "text": "Kept by 1.x"}]"#.utf8))
        XCTAssertEqual(kept, [.question("Kept by 1.x")], "a conversation of 1.x still opens")
    }

    /// v1.4 (a conversation in a draft, the plan's answer 8): a long conversation goes on, the oldest finished exchanges
    /// left out while the turn is larger than it may be; only a question whose own context is too large is refused.
    func off_testTheTurnLeavesOutTheOldestExchangesBeyondItsSize() {
        let long = String(repeating: "x", count: AssistantChat.maxBytes / 4)
        var talk = chat()
        for index in 0..<6 { talk = talk.asking("Q\(index)").answered(long) }
        talk = talk.asking("Last")
        let turn = talk.request(language: "en", context: context, consent: AssistantAgreement(version: "2.0"))
        XCTAssertLessThanOrEqual(turn.data.count, AssistantChat.maxBytes, "it fits a turn")
        let history = turn["history"]?.items ?? []
        XCTAssertEqual(history.first?["kind"], .string("question"), "it starts on a question")
        XCTAssertEqual(history.last?["text"], .string("Last"), "the question asked is always there")
        XCTAssertGreaterThan(history.count, 1, "with the latest exchanges before it")
        let alone = chat().asking("Last").request(language: "en", context: .string(String(repeating: "x", count: AssistantChat.maxBytes)), consent: AssistantAgreement(version: "2.0"))
        XCTAssertGreaterThan(alone.data.count, AssistantChat.maxBytes, "a context too large alone is not cut: the turn says so")
    }

    private func written(_ words: String) -> AssistantWritten {
        AssistantWritten(text: "\(words) [[key]]", answer: answer(words))
    }

    /// docs/assistant-answer.md, "As it is written": what is ready, the parts that stand of a broken off answer, and what
    /// was shown before a tool call, which goes back with it.
    func off_testTheRepliesOfAnAnswerAsItIsWritten() throws {
        func reply(_ json: String) throws -> AssistantReply? { AssistantReply(try XCTUnwrap(JSONValue.parse(json))) }
        guard case let .answering(ready)? = try reply(AssistantEvents.reply("answering", parts: 2)) else { return XCTFail("not read") }
        XCTAssertEqual(ready.text, "A minor, 2")
        XCTAssertEqual(ready.answer.parts.map(\.heading), ["Part 1", "Part 2"])
        XCTAssertEqual(try reply(AssistantEvents.reply("unanswered", parts: 2, reason: "cutOff")), .unanswered(reason: "cutOff", ready: ready))
        let calls = [AssistantToolCall(id: "1", name: "notes.read", arguments: .object([:]))]
        XCTAssertEqual(try reply(#"{"kind": "toolCalls", "entry": {"kind": "toolCalls", "text": "So far", "calls": [{"id": "1", "name": "notes.read", "arguments": {}}]}}"#),
                       .toolCalls(calls, written: "So far"))
        let entry = try JSONEncoder().encode(AssistantEntry.called(calls, written: "So far"))
        XCTAssertEqual(JSONValue.parse(entry)?["text"], .string("So far"), "the entry goes back as it came")
        XCTAssertNil(JSONValue.parse(try JSONEncoder().encode(AssistantEntry.called(calls)))?["text"])
    }

    /// Each time more of the answer is ready it is told, over a tool call too; what stands of one that breaks off is what
    /// the last reply says, or with none what was shown.
    func off_testAnAnswerGrowsAndWhatStandsOfOneThatBreaksOff() async {
        let call = AssistantToolCall(id: "c1", name: "notes.read", arguments: .object([:]))
        func ask(_ last: (AssistantReply?, RelayProblem?)) async -> (grown: [String], sent: [JSONValue], outcome: AssistantTurns.Outcome) {
            var grown: [String] = []
            var sent: [JSONValue] = []
            let turns = AssistantTurns(
                consent: AssistantAgreement(version: "2.0"),
                send: { body, ready in
                    sent.append(JSONValue.parse(body)!)
                    if sent.count == 1 {
                        await ready(self.written("One"))
                        return (.toolCalls([call], written: "One [[key]]"), nil)
                    }
                    await ready(self.written("One, two"))
                    return last
                },
                run: { _ in .object(["ok": .bool(true)]) },
                grown: { _, ready in grown.append(ready.text) }
            )
            let outcome = await turns.ask("Why?", in: chat(), context: context, language: "en")
            return (grown, sent, outcome)
        }
        let whole = await ask((.answer(written("One, two, three")), nil))
        XCTAssertEqual(whole.grown, ["One [[key]]", "One, two [[key]]"])
        XCTAssertEqual(whole.sent[1]["history"]?.items[1]["text"], .string("One [[key]]"), "the model goes on from what was shown")
        guard case let .answered(_, reply) = whole.outcome else { return XCTFail("no answer") }
        XCTAssertEqual(reply, answer("One, two, three"))

        let cases: [(last: (AssistantReply?, RelayProblem?), stands: String?, note: String)] = [
            ((.unanswered(reason: "cutOff", ready: written("One, two, half")), nil), "One, two, half", "mentor.reason.cutOff"),
            ((.unanswered(reason: "declined"), nil), nil, "mentor.reason.declined"),
            ((nil, .unreachable), "One, two", "mentor.unreachable"),
        ]
        for (last, stands, note) in cases {
            switch await ask(last).outcome {
            case let .brokenOff(chat, reply, why):
                XCTAssertEqual(reply, stands.map(answer), note)
                XCTAssertEqual(chat.history.last?.text, stands.map { "\($0) [[key]]" }, "the next question goes on from it")
                XCTAssertEqual(why, note)
            case let .unanswered(why):
                XCTAssertNil(stands, note)
                XCTAssertEqual(why, note)
            case .answered:
                XCTFail("not whole")
            }
        }
    }

    func off_testTheRepliesAndProblemsAreTheWebAppsOnes() {
        XCTAssertEqual(AssistantReply(.object(["kind": .string("notConfigured")])), .notConfigured)
        XCTAssertEqual(AssistantReply(JSONValue.parse(#"{"kind": "unanswered", "reason": "timeout"}"#)!), .unanswered(reason: "timeout"))
        let called = AssistantReply(JSONValue.parse(#"{"kind": "toolCalls", "entry": {"kind": "toolCalls", "calls": [{"id": "1", "name": "notes.read", "arguments": {"from": 3, "to": 4}}]}}"#)!)
        XCTAssertEqual(called, .toolCalls([AssistantToolCall(id: "1", name: "notes.read", arguments: .object(["from": .int(3), "to": .int(4)]))]))
        XCTAssertNil(AssistantReply(.object(["kind": .string("other")])))
        XCTAssertEqual(RelayProblem.of(status: 403, body: Data(#"{"code": "pro"}"#.utf8)), .pro)
        XCTAssertEqual(RelayProblem.of(status: 403, body: Data(#"{"code": "consent"}"#.utf8)), .consent)
        XCTAssertEqual(RelayProblem.of(status: 429, body: Data(#"{"code": "dailyCap"}"#.utf8)), .dailyCap)
        XCTAssertEqual(RelayProblem.of(status: 401, body: Data()), .notSignedIn)
        XCTAssertEqual(RelayProblem.of(status: 500, body: Data()), .server, "the server's own error is tried again")
        XCTAssertEqual(RelayProblem.of(status: 503, body: Data()), .server, "a cold start's answer too")
        XCTAssertEqual(RelayProblem.of(status: 400, body: Data(#"{"code": "badRequest"}"#.utf8)), .refused)
        XCTAssertEqual(RelayProblem.of(status: 413, body: Data()), .tooLarge)
        XCTAssertEqual(AssistantStatus(configured: true, allowed: true, pro: true, left: 3).note, nil)
        XCTAssertEqual(AssistantStatus(configured: false, allowed: true, pro: true, left: 3).note, "mentor.notConfigured")
        XCTAssertEqual(AssistantStatus(configured: true, allowed: true, pro: false, left: 3).note, "mentor.pro")
        XCTAssertEqual(AssistantStatus(configured: true, allowed: true, pro: true, left: 0).note, "mentor.dailyCap")
    }

    /// No answer says why in words, and the conversation stays as it was; a reason this iPad does not know, in general ones.
    func off_testAQuestionWithNoAnswerSaysWhyInBothLanguages() async throws {
        let reasons = ["declined", "cutOff", "empty", "toolLimit", "timeout", "modelError"]
        var notes: [String] = []
        for reason in reasons + ["somethingNew"] {
            let turns = AssistantTurns(consent: AssistantAgreement(version: "2.0"), send: { _, _ in (.unanswered(reason: reason), nil) }, run: { _ in .null })
            let outcome = await turns.ask("Why?", in: chat(), context: context, language: "en")
            guard case let .unanswered(note) = outcome else { return XCTFail("no answer, no words in its place") }
            notes.append(note)
        }
        XCTAssertEqual(Set(notes).count, reasons.count + 1, "each reason its own words")
        XCTAssertEqual(notes.last, "mentor.reason.other", "an unknown reason in general words")
        XCTAssertEqual(AssistantReply.note(unanswered: nil), "mentor.reason.other")
        for language in ["en", "ru"] {
            let text = UIText(language: language)
            for note in notes { XCTAssertNotEqual(text[note], note, "\(note) in \(language)") }
        }
    }

    /// Andrei, 2026-12-22, answer 6: a conversation kept by 1.x stays, its answer in the words it showed.
    func off_testAnAnswerKeptByAnEarlierVersionIsReadAsItsWords() throws {
        let kept = #"""
        {"id": "e1", "question": "Q", "scope": "S", "fallback": true, "reason": "timeout", "added": false, "asks": ["Why?"],
         "answer": [{"text": "It is in "}, {"text": "A minor, bars 1–8", "cites": "key", "link": {"kind": "key", "title": "A minor"}}]}
        """#
        let exchange = try JSONDecoder().decode(AssistantExchange.self, from: Data(kept.utf8))
        XCTAssertEqual(exchange.earlier, "It is in A minor")
        XCTAssertNil(exchange.reply)
        let again = try JSONDecoder().decode(AssistantExchange.self, from: JSONEncoder().encode(exchange))
        XCTAssertEqual(again, exchange, "kept again in this version's shape")
    }

    func off_testAQuestionRunsTheModelsCallsOnTheDeviceUntilTheAnswer() async {
        var sent: [JSONValue] = []
        var ran: [String] = []
        let turns = AssistantTurns(
            consent: AssistantAgreement(version: "2.0"),
            send: { body, _ in
                let turn = JSONValue.parse(body)!
                sent.append(turn)
                if turn["history"]?.items.last?["kind"] == .string("question") {
                    return (.toolCalls([AssistantToolCall(id: "c1", name: "notes.read", arguments: .object(["from": .int(3), "to": .int(3)]))]), nil)
                }
                return (.answer(AssistantWritten(text: "Four notes in [[key]].", answer: self.answer("Four notes"))), nil)
            },
            run: { call in
                ran.append(call.name)
                return .object(["tool": .string(call.name), "ok": .bool(true)])
            }
        )
        let outcome = await turns.ask("What is in bar 3?", in: chat(), context: context, language: "en")
        XCTAssertEqual(ran, ["notes.read"])
        XCTAssertEqual(sent.count, 2)
        XCTAssertEqual(sent[1]["history"]?.items.map { $0["kind"]?.string }, ["question", "toolCalls", "toolResults"])
        guard case let .answered(answered, shown) = outcome else { return XCTFail("no answer") }
        XCTAssertEqual(shown, answer("Four notes"))
        XCTAssertEqual(answered.history.last?.text, "Four notes in [[key]].", "the next question sends it with its links")
        XCTAssertEqual(answered.history.map(\.kind), [.question, .toolCalls, .toolResults, .answer])
        XCTAssertEqual(answered.resultsInQuestion.map(\.id), ["c1"])
    }

    func off_testAFailedTurnSendsNothingMoreAndChangesNothing() async {
        let refused = AssistantTurns(consent: AssistantAgreement(version: "2.0"), send: { _, _ in (nil, .dailyCap) }, run: { _ in .null })
        let outcome = await refused.ask("Why?", in: chat(), context: context, language: "en")
        XCTAssertEqual(outcome, .unanswered("mentor.dailyCap"))
        let off = AssistantTurns(consent: AssistantAgreement(version: "2.0"), send: { _, _ in (.notConfigured, nil) }, run: { _ in .null })
        let none = await off.ask("Why?", in: chat(), context: context, language: "en")
        XCTAssertEqual(none, .unanswered("mentor.notConfigured"))
    }

    func off_testCallsPastTheCapAreRefusedHereAsMusicCoreRefusesThem() async {
        var ran = 0
        let turns = AssistantTurns(
            consent: AssistantAgreement(version: "2.0"),
            send: { body, _ in
                let turn = JSONValue.parse(body)!
                if (turn["history"]?.items.count ?? 0) > 1 { return (.answer(self.written("Done")), nil) }
                let calls = (1...10).map { AssistantToolCall(id: "c\($0)", name: "notes.read", arguments: .object([:])) }
                return (.toolCalls(calls), nil)
            },
            run: { _ in
                ran += 1
                return .object(["ok": .bool(true)])
            }
        )
        let outcome = await turns.ask("All of it", in: chat(), context: context, language: "ru")
        XCTAssertEqual(ran, AssistantChat.mostToolCalls)
        guard case let .answered(answered, _) = outcome else { return XCTFail("no answer") }
        let refusals = answered.resultsInQuestion.filter { $0.content["ok"] == .bool(false) }
        XCTAssertEqual(refusals.count, 2)
        XCTAssertTrue(refusals[0].content["refusal"]?.string?.hasPrefix("На один вопрос") ?? false)
    }

    func off_testAFacadeErrorIsARefusalTheModelReads() {
        let refused = AssistantTurns.content(ofFacade: #"{"error": "badRequest", "message": "No bar 99."}"#, tool: "notes.read")
        XCTAssertEqual(refused, .object(["tool": .string("notes.read"), "ok": .bool(false), "refusal": .string("No bar 99.")]))
        let read = AssistantTurns.content(ofFacade: #"{"tool": "notes.read", "ok": true}"#, tool: "notes.read")
        XCTAssertEqual(read["ok"], .bool(true))
    }

    func off_testThePiecesConversationsStayOnTheIPadNewestFirst() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("assistant-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = AssistantStore(files: ConversationFiles(folder: folder))
        XCTAssertEqual(store.chats(of: "p1"), [])
        var older = chat()
        older.exchanges = [AssistantExchange(id: "e1", question: "First?", scope: "The whole piece")]
        var newer = older
        newer.id = "c2"
        newer.updated = Date(timeIntervalSince1970: 10)
        let empty = AssistantChat(id: "c3", started: Date(), updated: Date())
        store.keep([older, newer, empty], of: "piece/1 é")
        XCTAssertEqual(store.chats(of: "piece/1 é").map(\.id), ["c2", "c1"], "newest first, an empty one not kept")
        XCTAssertEqual(store.chats(of: "p1"), [], "another piece has its own")
        XCTAssertEqual(store.files.file(of: "a/b").lastPathComponent, "a_b.json")
    }

    /// Andrei, 2026-12-22, answer 6: every conversation stays until the musician deletes it or its piece; nothing goes silently.
    func off_testEveryConversationIsKeptUntilItsPieceIsDeleted() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("assistant-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = AssistantStore(files: ConversationFiles(folder: folder))
        let many = (0..<45).map { index in
            var one = chat()
            one.id = "c\(index)"
            one.exchanges = [AssistantExchange(id: "e\(index)", question: "Q\(index)", scope: "Bar 3")]
            return one
        }
        store.keep(many, of: "p1")
        store.keep([many[0]], of: "p2")
        XCTAssertEqual(store.chats(of: "p1").count, 45)
        store.files.removeAll(of: "p1")
        XCTAssertEqual(store.chats(of: "p1"), [])
        XCTAssertEqual(store.chats(of: "p2").count, 1, "another piece's stay")
    }

    private func asked(_ id: String, _ questions: String...) -> AssistantChat {
        var one = chat()
        one.id = id
        one.exchanges = questions.map { AssistantExchange(id: $0, question: $0, scope: "Bar 3") }
        return one
    }

    /// Each write is made over what is on the iPad, one after another, so no conversation is lost to another's.
    func off_testAConversationKeptLeavesTheOthersAndTheLastOneWrittenStays() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("assistant-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = AssistantStore(files: ConversationFiles(folder: folder))
        store.keep([asked("c1", "Old?")], of: "p1")
        store.keep([asked("c2", "First?")], of: "p1")
        store.keep([asked("c2", "First?", "Second?")], of: "p1")
        let kept = store.chats(of: "p1")
        XCTAssertEqual(Set(kept.map(\.id)), ["c1", "c2"])
        XCTAssertEqual(kept.first { $0.id == "c2" }?.exchanges.count, 2)
        store.keep([asked("c1")], of: "p1")
        XCTAssertEqual(store.chats(of: "p1").map(\.id), ["c2"], "one left with no question goes")
    }

    func off_testADamagedFileIsSetAsideNeverWrittenOverAndGoesWithItsPiece() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("assistant-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = AssistantStore(files: ConversationFiles(folder: folder))
        let damaged = Data("[{\"id\": \"c0\"".utf8)
        try damaged.write(to: store.files.file(of: "p1"))
        XCTAssertEqual(store.here(of: "p1"), .damaged)
        XCTAssertEqual(store.here(of: "p2"), .absent)

        store.keep([asked("c1", "Why?")], of: "p1")

        XCTAssertEqual(store.chats(of: "p1").map(\.id), ["c1"])
        let aside = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil).filter { $0.lastPathComponent != "p1.json" }
        XCTAssertEqual(aside.count, 1)
        XCTAssertEqual(try Data(contentsOf: XCTUnwrap(aside.first)), damaged)
        store.files.removeAll(of: "p1")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [])
    }

    func off_testNothingIsWrittenOverAFileThatCannotBeReadNow() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("assistant-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = AssistantStore(files: ConversationFiles(folder: folder))
        // A folder in the file's place is there and gives no data, as the file does while the iPad is locked.
        try FileManager.default.createDirectory(at: store.files.file(of: "p1"), withIntermediateDirectories: true)

        store.keep([asked("c1", "Why?")], of: "p1")

        XCTAssertEqual(store.here(of: "p1"), .unreadable)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), ["p1.json"])
    }
}
