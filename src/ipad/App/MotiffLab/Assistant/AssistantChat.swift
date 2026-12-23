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

    /// The first object anywhere in the value with this "id" and a "text": a fact of a digest or of a tool result,
    /// which a citation names, with the object itself (its "shows", "chord" and "key" since the Assistant links).
    func fact(_ id: String) -> (text: String, bars: ClosedRange<Int>?, item: JSONValue)? {
        switch self {
        case let .object(object):
            if object["id"]?.string == id, let text = object["text"]?.string {
                return (text, object["bars"]?.bars, self)
            }
            for key in object.keys.sorted() {
                if let found = object[key]?.fact(id) { return found }
            }
            return nil
        case let .array(array):
            for item in array {
                if let found = item.fact(id) { return found }
            }
            return nil
        default:
            return nil
        }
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

    /// The longest `about` a turn takes (music-core's TurnRequest.MaxAbout).
    static let longestAbout = 200

    static func question(_ text: String, about: String? = nil) -> AssistantEntry {
        AssistantEntry(kind: .question, text: text, about: about.map { String($0.prefix(longestAbout)) })
    }
    static func called(_ calls: [AssistantToolCall]) -> AssistantEntry { AssistantEntry(kind: .toolCalls, calls: calls) }
    static func resulted(_ results: [AssistantToolOutcome]) -> AssistantEntry { AssistantEntry(kind: .toolResults, results: results) }
    static func answered(_ text: String) -> AssistantEntry { AssistantEntry(kind: .answer, text: text) }
}

/// The server's reply to a turn (music-core's TurnReply): tool calls to run here, the checked answer, or no model. A
/// fallback answer says why the model's answer was not shown (`reason`, v1.2: AnswerCheck's reasons), when the API names it.
enum AssistantReply: Equatable, Sendable {
    case toolCalls([AssistantToolCall])
    case answer(text: String, fallback: Bool, reason: String? = nil, extras: AnswerExtras = AnswerExtras())
    case notConfigured

    init?(_ json: JSONValue) {
        switch json["kind"]?.string {
        case "notConfigured":
            self = .notConfigured
        case "answer":
            guard let text = json["text"]?.string else { return nil }
            let fallback = json["fallback"]?.isTrue ?? false
            self = .answer(text: text, fallback: fallback, reason: fallback ? json["reason"]?.string : nil, extras: AnswerExtras(json))
        case "toolCalls":
            guard let entry = json["entry"], entry["kind"]?.string == "toolCalls" else { return nil }
            let calls = entry["calls"]?.items.compactMap { call -> AssistantToolCall? in
                guard let id = call["id"]?.string, let name = call["name"]?.string, let arguments = call["arguments"] else { return nil }
                return AssistantToolCall(id: id, name: name, arguments: arguments)
            } ?? []
            guard !calls.isEmpty else { return nil }
            self = .toolCalls(calls)
        default:
            return nil
        }
    }
}

/// A piece of an answer: its words, and the fact it cites (its id and the engine's line for it) where it is a citation;
/// where the piece opens something (a chord, a key, a place, a term: the Assistant links, 2026-12-09), its link.
struct AnswerPiece: Codable, Equatable, Sendable {
    var text: String
    var cites: String?
    /// The bars the cited fact names, when it names some.
    var bars: ClosedRange<Int>?
    /// What the piece opens; nil for plain words and a fact with nothing to open (an answer kept from before too).
    var link: AnswerLink?

    /// The words the answer shows for the piece: a link's own words, else the text.
    var shown: String { link?.title ?? text }
}

/// A question and what came of it, as the conversation shows it.
struct AssistantExchange: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var question: String
    /// What it looked at: "This selection · bars 3–4" or "The whole piece".
    var scope: String
    var answer: [AnswerPiece] = []
    /// The answer is the engine's template, the model's having failed the check.
    var fallback = false
    /// Why it is the template, as the API names it (`AssistantReply.answer`); nil when it named none or the model's answer
    /// was shown.
    var reason: String?
    /// Why there is no answer, as a UI text key ("mentor.signIn"); nil once answered.
    var note: String?
    /// The drafts the question's tool calls made (#582 item 17.3), to accept or cancel; nil when none.
    var drafts: [AssistantDraftOffer]?
    /// The practice actions its tool calls suggested (`practice.suggest`, v1.2), one button each; nil when none.
    var practice: [AssistantPracticeOffer]?
    /// The steps its tool calls proposed in a draft's place (v1.2 step 8), to hear and accept or refuse; nil when none.
    var proposals: [AssistantPlaceProposal]?
    /// The questions to ask next and the engine's actions under the answer (the Assistant links); nil when none.
    var asks: [String]?
    var actions: [AnswerActionOffer]?

    /// The text key that says in words why the answer is the engine's template (v1.2, assistant option A item 4): one for
    /// each reason the API names, a general one for a reason this iPad does not know; nil when there is no fallback or the
    /// API named no reason (an answer kept from before).
    var reasonKey: String? {
        guard fallback, let reason else { return nil }
        switch reason {
        case "empty": return "mentor.reason.empty"
        case "tooLong": return "mentor.reason.tooLong"
        case "noCitation": return "mentor.reason.noCitation"
        case "unknownFact": return "mentor.reason.unknownFact"
        case "timeout": return "mentor.reason.timeout"
        case "modelError": return "mentor.reason.modelError"
        case "toolNotAllowed": return "mentor.reason.toolNotAllowed"
        case "badArguments": return "mentor.reason.badArguments"
        case "tooManyCalls": return "mentor.reason.tooManyCalls"
        default: return "mentor.reason.other"
        }
    }

    /// The exchange with the player's decision on one of its drafts, and why it could not be accepted when it could not.
    mutating func mark(_ draft: String, _ state: AssistantDraftOffer.Decision, problem: String? = nil) {
        guard let index = drafts?.firstIndex(where: { $0.id == draft }) else { return }
        drafts?[index].state = state
        drafts?[index].problem = problem
    }
}

/// A conversation with the assistant about one piece, as the device keeps it (the lead's decision 4; music-core's
/// AssistantSession, 0028 section 4): the history the next turn sends and the exchanges it shows. The server keeps
/// nothing between turns. The history holds only answered questions: a turn that fails leaves it as it was.
struct AssistantChat: Codable, Equatable, Sendable, Identifiable {
    /// The most entries one turn sends, and the largest turn in bytes (music-core's TurnRequest).
    static let maxEntries = 40
    static let maxBytes = 256 * 1024
    /// The most tool calls for one question (AssistantRoles.MostToolCalls).
    static let mostToolCalls = 8

    var id: String
    var started: Date
    var updated: Date
    /// "mentor" or "proposer" (the assistant edits the notes).
    var role: String
    var history: [AssistantEntry] = []
    var exchanges: [AssistantExchange] = []

    /// The musician's own name for it («Переименовать»); nil until they give one, and in a conversation kept by 1.x.
    var name: String?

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

    /// The tool results since the last question: with the context, where an answer's citations are found.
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

    func called(_ calls: [AssistantToolCall]) -> AssistantChat {
        var next = self
        next.history.append(.called(calls))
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

    /// The turn's body (format v2): the consent it goes under, the role, the language, the context and the history, the
    /// oldest finished exchanges left out, and counted for the model ("leftOut"), while there are more than `maxEntries`
    /// entries or (v1.4) while the body is larger than a turn takes (`maxBytes`), so a long conversation goes on and only a
    /// question whose context alone is too large is refused.
    func request(language: String, context: JSONValue, consent: AssistantAgreement) -> JSONValue {
        var sent = history
        var left = 0
        var fields: [String: JSONValue] = [
            "version": .int(2), "consent": consent.json, "role": .string(role), "language": .string(language), "context": context,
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

    /// The conversation with a question's exchange joined: last, or in the place of the same question kept with no answer
    /// yet. Answered, the question and its `answer` (as the next turn sends it) join the history after what is there now;
    /// with no answer the history stays as it was.
    mutating func join(_ exchange: AssistantExchange, answer: String?, at now: Date = Date()) {
        if let answer { self = asking(exchange.question, about: exchange.scope).answered(answer) }
        if let index = exchanges.firstIndex(where: { $0.id == exchange.id }) {
            exchanges[index] = exchange
        } else {
            exchanges.append(exchange)
        }
        updated = now
    }

    /// An answer as the conversation shows it: its words and each [[id]] it cites, found where the turn gave it (the
    /// context's digest or a tool result), as the engine's line for that fact with what it opens (`AnswerLink`); an id
    /// found nowhere is left out. A [[term.id|words]] is its words, linked to the term the context lists. Where the words
    /// just before a citation already name what it shows ("Am [[chord.5.1]]"), they are not said twice.
    static func pieces(of answer: String, context: JSONValue, results: [AssistantToolOutcome]) -> [AnswerPiece] {
        var pieces: [AnswerPiece] = []
        var rest = Substring(answer)
        while let open = rest.range(of: "[["), let close = rest.range(of: "]]", range: open.upperBound..<rest.endIndex) {
            if open.lowerBound > rest.startIndex { pieces.append(AnswerPiece(text: String(rest[..<open.lowerBound]))) }
            let id = String(rest[open.upperBound..<close.lowerBound])
            if AnswerLink.isTerm(id) {
                pieces.append(AnswerLink.term(id, in: context))
            } else if let fact = context.fact(id) ?? results.lazy.compactMap({ $0.content.fact(id) }).first {
                let link = AnswerLink(fact.item)
                if let link, let last = pieces.last, last.cites == nil, last.link == nil, let said = AnswerLink.saying(link.title, before: last.text) {
                    pieces[pieces.count - 1].text = said
                }
                pieces.append(AnswerPiece(text: fact.text, cites: id, bars: fact.bars, link: link))
            }
            rest = rest[close.upperBound...]
        }
        if !rest.isEmpty { pieces.append(AnswerPiece(text: String(rest))) }
        return pieces
    }
}
