import Foundation

/// A draft the assistant's tool made for a question (#582 item 17.3, «Помощник правит ноты»; music-core's AssistantDraft as
/// a tool result writes it): what changes, in the engine's words, and the call that made it. Nothing is applied: Accept
/// has music-core make it again from that call over the notes as they are now (`corrections.acceptDraft`), which adds its
/// edits as ordinary corrections, so a draft of notes that have since changed is refused rather than applied.
struct AssistantDraftOffer: Codable, Equatable, Sendable, Identifiable {
    /// The player's decision on it.
    enum Decision: String, Codable, Sendable {
        case proposed, accepted, cancelled
    }

    /// A note's values as the draft names them: its pitch, bar, place in the bar and length.
    struct Values: Codable, Equatable, Sendable {
        var pitch: String
        var bar: Int
        var at: String
        var length: String
    }

    /// One note the draft changes, removes or adds, by its address in the bar.
    struct Edit: Codable, Equatable, Sendable {
        var kind: String
        var address: String?
        var before: Values?
        var after: Values?
    }

    var id: String
    /// The call that made it: the tool, its arguments and the draft's place among the call's drafts.
    var tool: String
    var parameters: JSONValue
    var index: Int
    var title: String?
    /// What changes, written by the engine from the diff.
    var explanation: String
    var edits: [Edit]
    /// The operation's rules it raises without being blocked, in the engine's words.
    var flags: [String]
    var state = Decision.proposed
    /// Why Accept did not take it, in music-core's words (empty when it gave none); nil otherwise.
    var problem: String?

    /// The first and last bars it touches.
    var firstBar: Int? { bars.min() }
    var lastBar: Int? { bars.max() }

    private var bars: [Int] { edits.flatMap { [$0.before?.bar, $0.after?.bar].compactMap { $0 } } }

    /// The drafts the question's tool calls made, in the order the calls came, each with the call it was made by, as
    /// music-core's AssistantSession.Resulted keeps them; a draft that changes nothing, or that the answer only compares
    /// with the notes (`compared`), is left out.
    static func offers(in chat: AssistantChat, compared: [AssistantAnswer.Draft] = []) -> [AssistantDraftOffer] {
        chat.proposedInQuestion.compactMap { made in
            compared.contains(AssistantAnswer.Draft(call: made.call.id, index: made.index)) ? nil : offer(made.draft, call: made.call, index: made.index)
        }
    }

    static func offer(_ draft: JSONValue, call: AssistantToolCall, index: Int) -> AssistantDraftOffer? {
        let edits = draft["edits"]?.items.compactMap { edit -> Edit? in
            guard let kind = edit["kind"]?.string else { return nil }
            return Edit(kind: kind, address: edit["address"]?.string, before: values(edit["before"]), after: values(edit["after"]))
        } ?? []
        guard !edits.isEmpty else { return nil }
        return AssistantDraftOffer(
            id: UUID().uuidString, tool: call.name, parameters: call.arguments, index: index, title: draft["title"]?.string,
            explanation: draft["explanation"]?.string ?? "", edits: edits, flags: draft["flags"]?.items.compactMap(\.string) ?? []
        )
    }

    private static func values(_ json: JSONValue?) -> Values? {
        guard let json, let pitch = json["pitch"]?.string, let bar = json["bar"]?.int else { return nil }
        return Values(pitch: pitch, bar: bar, at: json["at"]?.string ?? "", length: json["length"]?.string ?? "")
    }

    /// The request that accepts it (`corrections.acceptDraft`): the bar whose notes the answer lists, and the call.
    var acceptRequest: JSONValue? {
        guard let bar = firstBar else { return nil }
        return .object(["bar": .int(bar), "tool": .string(tool), "parameters": parameters, "index": .int(index)])
    }
}

/// A draft an answer only compares with the notes («Сыграть оба варианта», `AssistantAnswer.Action.compare`): the call that
/// made it, from which music-core makes it again to be heard (`playback` "of": "draft"). Kept with the exchange, since the
/// conversation's history keeps no tool calls.
struct AssistantComparedDraft: Codable, Equatable, Sendable {
    var draft: AssistantAnswer.Draft
    var tool: String
    var parameters: JSONValue

    /// The drafts `reply` compares, among those the question's calls made.
    static func of(_ reply: AssistantAnswer, in chat: AssistantChat) -> [AssistantComparedDraft] {
        let compared = reply.compared
        return chat.proposedInQuestion.compactMap { made in
            let draft = AssistantAnswer.Draft(call: made.call.id, index: made.index)
            return compared.contains(draft) ? AssistantComparedDraft(draft: draft, tool: made.call.name, parameters: made.call.arguments) : nil
        }
    }

    /// `playback` of the notes with the draft in place, moved by `semitones` as the piece sounds now.
    func playback(semitones: Int) -> String {
        facadeRequest(KeyChoice.fields(["of": "draft", "tool": tool, "parameters": parameters.foundation, "index": draft.index], moved: semitones))
    }
}
