import Foundation

/// One question's turns (0028 section 4): the device sends the turn, runs the tool calls that come back in music-core and
/// sends their results, until the answer, of which each part is told as it is ready. Nothing is applied to the piece; a
/// draft a tool made waits in its result for the player. The conversation keeps the question only with an answer or the
/// parts of one that broke off. The sending and the running are given, so the rule is tested without a server.
struct AssistantTurns {
    /// The consent the turns go under, which each names.
    var consent: AssistantAgreement
    /// Sends a turn's body (JSON, format v2), telling what is ready of the answer each time there is more of it: the last
    /// reply, or the problem.
    var send: (Data, @escaping (AssistantWritten) async -> Void) async -> (AssistantReply?, RelayProblem?)
    /// Runs one tool call on the device (facade `assistant.call`): what the tool answered.
    var run: (AssistantToolCall) async -> JSONValue
    /// Told all that is ready of the answer, with the conversation it is written in.
    var grown: (AssistantChat, AssistantWritten) async -> Void = { _, _ in }

    enum Outcome: Equatable {
        /// The conversation with the question and its answer, and the answer as the app draws it.
        case answered(AssistantChat, AssistantAnswer)
        /// The same with the parts that stand of an answer that broke off, and why, as a UI text key.
        case brokenOff(AssistantChat, AssistantAnswer, String)
        /// Why there is no answer, as a UI text key; nothing changed.
        case unanswered(String)

        /// `ready`: what stands of the answer; nil for nothing.
        static func ended(_ note: String, _ session: AssistantChat, _ ready: AssistantWritten?) -> Outcome {
            ready.map { .brokenOff(session.answered($0.text), $0.answer, note) } ?? .unanswered(note)
        }
    }

    /// `about`: what the question is asked about, in words, which a later question sends with it.
    func ask(_ question: String, about: String? = nil, in chat: AssistantChat, context: JSONValue, language: String) async -> Outcome {
        var session = chat.asking(question, about: about)
        // What the musician has been shown: it stays unless the last reply says otherwise (docs/assistant-answer.md).
        var shown: AssistantWritten?
        for _ in 0...(AssistantChat.mostToolCalls + 1) {
            let body = session.request(language: language, context: context, consent: consent).data
            if body.count > AssistantChat.maxBytes { return .ended("mentor.tooLarge", session, shown) }
            let asked = session
            let (reply, problem) = await send(body) { ready in
                shown = ready
                await grown(asked, ready)
            }
            switch reply {
            case nil, .answering?:
                return .ended((problem ?? .unreachable).note, session, shown)
            case .notConfigured?:
                return .ended("mentor.notConfigured", session, shown)
            case let .toolCalls(calls, written)?:
                let before = session.toolCallsInQuestion
                var results: [AssistantToolOutcome] = []
                for (index, call) in calls.enumerated() {
                    let content: JSONValue
                    if before + index >= AssistantChat.mostToolCalls {
                        content = Self.refusal(call.name, language: language)
                    } else {
                        content = await run(call)
                    }
                    results.append(AssistantToolOutcome(id: call.id, name: call.name, content: content))
                }
                session = session.called(calls, written: written).resulted(results)
            case let .unanswered(reason, ready)?:
                return .ended(AssistantReply.note(unanswered: reason), session, ready)
            case let .answer(written)?:
                return .answered(session.answered(written.text), written.answer)
            }
        }
        return .ended("mentor.unreachable", session, shown)
    }

    /// A call past the cap, answered as music-core's TurnRunner answers it, so the model is told and answers with what it has.
    static func refusal(_ tool: String, language: String) -> JSONValue {
        let words = language == "ru"
            ? "На один вопрос — не больше \(AssistantChat.mostToolCalls) вызовов инструментов; ответьте по тому, что уже есть."
            : "A question takes at most \(AssistantChat.mostToolCalls) tool calls; answer with what you have."
        return .object(["tool": .string(tool), "ok": .bool(false), "refusal": .string(words)])
    }

    /// A tool's answer from the facade, or a refusal the model reads when music-core could not run it.
    static func content(ofFacade answer: String, tool: String) -> JSONValue {
        guard let json = JSONValue.parse(answer), case .object = json else {
            return .object(["tool": .string(tool), "ok": .bool(false), "refusal": .string("The tool could not run.")])
        }
        if let error = json["error"] {
            return .object(["tool": .string(tool), "ok": .bool(false), "refusal": json["message"] ?? error])
        }
        return json
    }
}
