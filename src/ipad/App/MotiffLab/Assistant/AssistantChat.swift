import Foundation

/// A JSON value as music-core and the Motiff Lab API write it, kept as it came (integers stay integers), so the device can
/// keep a conversation, send it back and look into it without knowing every shape.
enum JSONValue: Codable, Equatable, Sendable {
    case null
    case bool(Bool)
    case int(Int)
    case double(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if value.decodeNil() {
            self = .null
        } else if let bool = try? value.decode(Bool.self) {
            self = .bool(bool)
        } else if let int = try? value.decode(Int.self) {
            self = .int(int)
        } else if let double = try? value.decode(Double.self) {
            self = .double(double)
        } else if let string = try? value.decode(String.self) {
            self = .string(string)
        } else if let array = try? value.decode([JSONValue].self) {
            self = .array(array)
        } else {
            self = .object(try value.decode([String: JSONValue].self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var value = encoder.singleValueContainer()
        switch self {
        case .null: try value.encodeNil()
        case let .bool(bool): try value.encode(bool)
        case let .int(int): try value.encode(int)
        case let .double(double): try value.encode(double)
        case let .string(string): try value.encode(string)
        case let .array(array): try value.encode(array)
        case let .object(object): try value.encode(object)
        }
    }

    /// The value in a JSON text; nil when it is not JSON.
    static func parse(_ text: String) -> JSONValue? {
        parse(Data(text.utf8))
    }

    static func parse(_ data: Data) -> JSONValue? {
        try? JSONDecoder().decode(JSONValue.self, from: data)
    }

    /// The value as JSON text, keys in a stable order.
    var data: Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(self)) ?? Data("null".utf8)
    }

    var text: String { String(decoding: data, as: UTF8.self) }

    /// The value as Foundation's JSON objects, for a request built with `facadeRequest`.
    var foundation: Any {
        (try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])) ?? NSNull()
    }

    subscript(key: String) -> JSONValue? {
        if case let .object(object) = self { return object[key] }
        return nil
    }

    var string: String? {
        if case let .string(string) = self { return string }
        return nil
    }

    var int: Int? {
        if case let .int(int) = self { return int }
        return nil
    }

    var items: [JSONValue] {
        if case let .array(array) = self { return array }
        return []
    }

    var isTrue: Bool { self == .bool(true) }

    /// {"from", "to"} as bars; nil when it is not.
    var bars: ClosedRange<Int>? {
        guard let from = self["from"]?.int, let to = self["to"]?.int, from <= to else { return nil }
        return from...to
    }
}

/// A tool call of the model, to run on the device, and what it answered (music-core's ToolCall and ToolOutcome).
struct AssistantToolCall: Codable, Equatable, Sendable {
    var id: String
    var name: String
    var arguments: JSONValue
}

struct AssistantToolOutcome: Codable, Equatable, Sendable {
    var id: String
    var name: String
    var content: JSONValue
}

/// One entry of the history a turn sends (format v2, music-core's TurnEntry): a question with what it was asked about, the
/// model's tool calls, the device's results, or an answer.
struct AssistantEntry: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable {
        case question, toolCalls, toolResults, answer
    }

    var kind: Kind
    var text: String?
    /// What a question was asked about, in words («Фраза 2»); nil for the other kinds and in a conversation kept by 1.x.
    var about: String?
    var calls: [AssistantToolCall]?
    var results: [AssistantToolOutcome]?

    /// The longest `about` a turn takes (music-core's TurnRequest.MaxAbout), in UTF-16 units as it counts them.
    static let longestAbout = 200

    static func question(_ text: String, about: String? = nil) -> AssistantEntry {
        AssistantEntry(kind: .question, text: text, about: about.map { String(decoding: $0.utf16.prefix(longestAbout), as: UTF16.self) })
    }
    /// `written`: what of the answer that turn showed before the model asked for the tools; the answer goes on below it.
    static func called(_ calls: [AssistantToolCall], written: String? = nil) -> AssistantEntry { AssistantEntry(kind: .toolCalls, text: written, calls: calls) }
    static func resulted(_ results: [AssistantToolOutcome]) -> AssistantEntry { AssistantEntry(kind: .toolResults, results: results) }
    static func answered(_ text: String) -> AssistantEntry { AssistantEntry(kind: .answer, text: text) }
}

/// An answer, or its parts that are ready, as the app draws it, with its text as the history keeps it.
struct AssistantWritten: Equatable, Sendable {
    var text: String
    var answer: AssistantAnswer

    /// The "text" and "answer" of a reply; nil when it has none.
    init?(_ json: JSONValue) {
        guard let text = json["text"]?.string, let shape = json["answer"],
              let answer = try? JSONDecoder().decode(AssistantAnswer.self, from: shape.data) else { return nil }
        self.init(text: text, answer: answer)
    }

    init(text: String, answer: AssistantAnswer) {
        self.text = text
        self.answer = answer
    }
}

/// The server's reply to a turn (music-core's TurnReply; `AssistantAnswer`'s contract, "The reply"): tool calls to run
/// here, what is ready of an answer still being written, the whole one, why there is none, or no model.
enum AssistantReply: Equatable, Sendable {
    /// `written`: what of the answer this turn showed before the model asked for the tools; it goes back as it came.
    case toolCalls([AssistantToolCall], written: String? = nil)
    /// Everything that is ready so far; another reply follows.
    case answering(AssistantWritten)
    case answer(AssistantWritten)
    /// `ready`: the parts that stand of an answer that broke off.
    case unanswered(reason: String?, ready: AssistantWritten? = nil)
    case notConfigured

    init?(_ json: JSONValue) {
        switch json["kind"]?.string {
        case "notConfigured":
            self = .notConfigured
        case "answering":
            guard let ready = AssistantWritten(json) else { return nil }
            self = .answering(ready)
        case "answer":
            guard let written = AssistantWritten(json) else { return nil }
            self = .answer(written)
        case "unanswered":
            self = .unanswered(reason: json["reason"]?.string, ready: AssistantWritten(json))
        case "toolCalls":
            guard let entry = json["entry"], entry["kind"]?.string == "toolCalls" else { return nil }
            let calls = entry["calls"]?.items.compactMap { call -> AssistantToolCall? in
                guard let id = call["id"]?.string, let name = call["name"]?.string, let arguments = call["arguments"] else { return nil }
                return AssistantToolCall(id: id, name: name, arguments: arguments)
            } ?? []
            guard !calls.isEmpty else { return nil }
            self = .toolCalls(calls, written: entry["text"]?.string)
        default:
            return nil
        }
    }

    /// The UI text key that says why the model gave no answer; a reason this iPad does not know, in general words.
    static func note(unanswered reason: String?) -> String {
        let known = ["declined", "cutOff", "empty", "toolLimit", "timeout", "modelError", "keyRefused", "modelNotAllowed", "noCredit", "rateLimit"]
        return "mentor.reason.\(reason.flatMap { known.contains($0) ? $0 : nil } ?? "other")"
    }
}

/// A question and what came of it, as the conversation shows it.
struct AssistantExchange: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var question: String
    /// What it looked at: "Фраза 2, такты 5–8; такты 13–16" or "The whole piece".
    var scope: String
    /// The other bars it named in its words, whose notes went with it; nil for none.
    var named: [ClosedRange<Int>]?
    /// The checked answer, or the parts of one that broke off (`note` says why); nil when there is none, and for one kept
    /// by 1.x (`earlier`).
    var reply: AssistantAnswer?
    /// The words of an answer kept by 1.x, which had no parts: Andrei, 2026-12-22, every conversation stays.
    var earlier: String?
    /// Why there is no answer, or no more of it, as a UI text key ("mentor.signIn"); nil once answered whole.
    var note: String?
    /// The app's own line of what it did for the question, in the words of the time (canvas B-24e); nil when nothing.
    var done: SaidWords?
    /// The drafts the question's tool calls made (#582 item 17.3), to accept or cancel; nil when none.
    var drafts: [AssistantDraftOffer]?
    /// The drafts its answer only compares with the notes, to be heard; nil when none.
    var compared: [AssistantComparedDraft]?
    /// The steps its tool calls proposed in a draft's place (v1.2 step 8), to hear and accept or refuse; nil when none.
    var proposals: [AssistantPlaceProposal]?
    /// What the musician asked to remember, on its card; nil when nothing.
    var observations: [AssistantObservationOffer]?

    /// The exchange with the player's decision on one of its drafts, and why it could not be accepted when it could not.
    mutating func mark(_ draft: String, _ state: AssistantDraftOffer.Decision, problem: String? = nil) {
        guard let index = drafts?.firstIndex(where: { $0.id == draft }) else { return }
        drafts?[index].state = state
        drafts?[index].problem = problem
    }

    /// The exchange with the musician's decision on a step proposed in a draft.
    mutating func decide(_ proposal: String, _ state: AssistantDraftOffer.Decision) {
        guard let index = proposals?.firstIndex(where: { $0.id == proposal }) else { return }
        proposals?[index].state = state
    }

    /// Whether `other` asks the same about the same and has the same answer.
    func saysAs(_ other: AssistantExchange) -> Bool {
        question == other.question && scope == other.scope && reply == other.reply
    }

    /// The exchange with one of its observations' cards as it stands now.
    mutating func put(_ offer: AssistantObservationOffer) {
        guard let index = observations?.firstIndex(where: { $0.id == offer.id }) else { return }
        observations?[index] = offer
    }
}

extension AssistantExchange {
    private enum KeptBefore: String, CodingKey { case answer }
    private struct Piece: Decodable {
        struct Link: Decodable { var title: String }
        var text: String
        var link: Link?
    }

    /// Kept by this version, or by 1.x, whose answer was a list of pieces of text.
    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        id = try fields.decode(String.self, forKey: .id)
        question = try fields.decode(String.self, forKey: .question)
        scope = try fields.decode(String.self, forKey: .scope)
        named = try fields.decodeIfPresent([ClosedRange<Int>].self, forKey: .named)
        reply = try fields.decodeIfPresent(AssistantAnswer.self, forKey: .reply)
        earlier = try fields.decodeIfPresent(String.self, forKey: .earlier)
        note = try fields.decodeIfPresent(String.self, forKey: .note)
        done = try fields.decodeIfPresent(SaidWords.self, forKey: .done)
        drafts = try fields.decodeIfPresent([AssistantDraftOffer].self, forKey: .drafts)
        compared = try fields.decodeIfPresent([AssistantComparedDraft].self, forKey: .compared)
        proposals = try fields.decodeIfPresent([AssistantPlaceProposal].self, forKey: .proposals)
        observations = try fields.decodeIfPresent([AssistantObservationOffer].self, forKey: .observations)
        if let pieces = try decoder.container(keyedBy: KeptBefore.self).decodeIfPresent([Piece].self, forKey: .answer), !pieces.isEmpty {
            earlier = pieces.map { $0.link?.title ?? $0.text }.joined()
        }
    }
}

/// A conversation with the assistant about one piece, as the device keeps it (the lead's decision 4; music-core's
/// AssistantSession, 0028 section 4): the history the next turn sends and the exchanges it shows. The server keeps
/// nothing between turns. The history holds only questions with an answer, or with the parts of one that broke off: a
/// question with none leaves it as it was.
struct AssistantChat: Codable, Equatable, Sendable, Identifiable {
    /// The most entries one turn sends, and the largest turn in bytes (music-core's TurnRequest).
    static let maxEntries = 40
    static let maxBytes = 256 * 1024
    /// The most tool calls for one question (OfferedTools.MostToolCalls).
    static let mostToolCalls = 8

    var id: String
    var started: Date
    var updated: Date
    var history: [AssistantEntry] = []
    var exchanges: [AssistantExchange] = []

    /// The musician's own name for it («Переименовать»); nil until they give one, and in a conversation kept by 1.x.
    var name: String?

    /// Its bars go by the paper's numbers; nil in one kept before 1.28, until `renumber`.
    var printedBars: Bool? = true

    /// The conversation's name in the list: the musician's, else its first question.
    var title: String { name ?? exchanges.first?.question ?? "" }

    /// The tool calls made since the last question.
    var toolCallsInQuestion: Int {
        history[lastQuestion...].reduce(0) { $0 + ($1.calls?.count ?? 0) }
    }

    /// The tool calls since the last question, with the arguments a draft is made again from.
    var callsInQuestion: [AssistantToolCall] {
        history[lastQuestion...].flatMap { $0.calls ?? [] }
    }

    /// The tool results since the last question.
    var resultsInQuestion: [AssistantToolOutcome] {
        history[lastQuestion...].flatMap { $0.results ?? [] }
    }

    /// What the tool calls since the last question proposed, in the order the calls came: each entry of a result's "drafts"
    /// with the call that made it and its place among the call's drafts, as music-core's AssistantSession.Resulted keeps
    /// them (a draft of the notes, or since v1.2 a step in a draft's place).
    var proposedInQuestion: [(call: AssistantToolCall, draft: JSONValue, index: Int)] {
        let calls = callsInQuestion
        return resultsInQuestion.flatMap { result -> [(call: AssistantToolCall, draft: JSONValue, index: Int)] in
            guard let call = calls.first(where: { $0.id == result.id }) else { return [] }
            return result.content["drafts"]?.items.enumerated().map { (call: call, draft: $1, index: $0) } ?? []
        }
    }

    private var lastQuestion: Int {
        history.lastIndex { $0.kind == .question } ?? history.count
    }

    /// The conversation with the question asked; the history keeps it once it is answered (`answered`). An earlier question
    /// goes on as its words and its answer: its tools read the piece as it was then (ADR 0045 section 2).
    func asking(_ question: String, about: String? = nil) -> AssistantChat {
        var next = self
        next.history.removeAll { $0.kind == .toolCalls || $0.kind == .toolResults }
        next.history.append(.question(question, about: about))
        return next
    }

    func called(_ calls: [AssistantToolCall], written: String? = nil) -> AssistantChat {
        var next = self
        next.history.append(.called(calls, written: written))
        return next
    }

    func resulted(_ results: [AssistantToolOutcome]) -> AssistantChat {
        var next = self
        next.history.append(.resulted(results))
        return next
    }

    func answered(_ text: String) -> AssistantChat {
        var next = self
        next.history.append(.answered(text))
        return next
    }

    /// The turn's body (format v2): the consent it goes under, the language, the context and the history, the
    /// oldest finished exchanges left out, and counted for the model ("leftOut"), while there are more than `maxEntries`
    /// entries or (v1.4) while the body is larger than a turn takes (`maxBytes`), so a long conversation goes on and only a
    /// question whose context alone is too large is refused.
    func request(language: String, context: JSONValue, consent: AssistantAgreement) -> JSONValue {
        var sent = history
        var left = 0
        var fields: [String: JSONValue] = [
            "version": .int(2), "consent": consent.json, "language": .string(language), "context": context,
            "history": Self.entries(sent),
        ]
        while sent.count > Self.maxEntries || JSONValue.object(fields).data.count > Self.maxBytes,
              let next = Self.nextQuestion(in: sent) {
            sent = Array(sent[next...])
            left += 1
            fields["history"] = Self.entries(sent)
            fields["leftOut"] = .int(left)
        }
        return .object(fields)
    }

    private static func entries(_ history: [AssistantEntry]) -> JSONValue {
        JSONValue.parse((try? JSONEncoder().encode(history)) ?? Data()) ?? .array([])
    }

    /// Where the question after the first one starts; nil when the history holds no other.
    private static func nextQuestion(in history: [AssistantEntry]) -> Int? {
        history.indices.dropFirst().first { history[$0].kind == .question }
    }

    /// The conversation with a question's exchange joined. With an answer, or the parts of one that broke off, the
    /// question and its `answer` (as the next turn sends it) join the history too; with none it stays as it was.
    mutating func join(_ exchange: AssistantExchange, answer: String?, at now: Date = Date()) {
        if let answer { self = asking(exchange.question, about: exchange.scope).answered(answer) }
        exchanges.append(exchange)
        updated = now
    }
}
