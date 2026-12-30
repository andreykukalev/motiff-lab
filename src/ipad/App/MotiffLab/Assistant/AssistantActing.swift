import Foundation

/// Words of the app with bars in numerals on the screen, and the same for VoiceOver with the bars in words.
struct SaidWords: Codable, Equatable, Sendable {
    var shown: String
    var spoken: String
}

/// Does in the open piece what a question asked of the app (ADR 0045, section 5): music-core has checked the call and
/// found its place, and the piece does it by the same means as its own buttons.
@MainActor
protocol AssistantActing: AnyObject {
    /// Does the `action` of the tool `tool` for the question `question`; false when it could not, which the app's line says.
    func act(_ tool: String, _ action: JSONValue, for question: String) async -> Bool
    /// Whether anything was done for the question: asked again, it would be done twice.
    func did(for question: String) -> Bool
    /// The app's own line of what it did for the question and what it could not; nil when it was asked to do nothing.
    func told(for question: String) -> SaidWords?
}

/// A tool call music-core answered with an action for the app to do, and what the model reads of it then.
struct AssistantActCall {
    let tool: String
    let kind: String
    let action: JSONValue

    /// nil for the answer of a tool that asks nothing of the app, for one whose action only the musician does, on its card
    /// ("offer", `AssistantObservationOffer`), and for a refusal.
    init?(_ answer: JSONValue) {
        guard answer["ok"]?.isTrue == true, let action = answer["action"], let tool = answer["tool"]?.string, let kind = answer["kind"]?.string,
              kind != "offer"
        else { return nil }
        self.tool = tool
        self.kind = kind
        self.action = action
    }

    /// The part of the question's context the action changes, which goes back as it is after it (ADR 0045, section 2).
    var changes: String? {
        ["mark.label": "labels", "mark.bookmark": "bookmarks", "mark.boundary": "phrases"][tool]
    }

    /// The part `name` of the musician's layer of `context`, as music-core wrote it (`ContextPart.Write`).
    private static func part(_ name: String, of context: JSONValue?) -> JSONValue? {
        context?["layers"]?["musician"]?.items.first { $0["part"]?.string == name }
    }

    /// What the model reads: that it is done, with `context`'s changed part; or that it could not be, without the reason,
    /// which may be of the sound's state and that never goes to the model (ADR 0045, section 4). "told" says that the
    /// app's own line holds the reason, which tells it from a refusal of music-core's (`AnswerGround.Acted`).
    func result(done: Bool, context: JSONValue? = nil, language: String) -> JSONValue {
        var fields: [String: JSONValue] = ["tool": .string(tool), "kind": .string(kind), "ok": .bool(done)]
        if done {
            if let changes, let part = Self.part(changes, of: context) { fields[changes] = part }
        } else {
            fields["told"] = .bool(true)
            fields["refusal"] = .string(language == "ru" ? "Приложение не смогло это сделать и само сказало музыканту почему."
                : "The app could not do it and has told the musician why itself.")
        }
        return .object(fields)
    }
}
