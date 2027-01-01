import Foundation

/// What a message to us is about, the four tiles of «Написать нам» (behavior.md, part 13); the server's names.
enum FeedbackTopic: String, Codable, CaseIterable, Sendable {
    case broken, translation, music, question

    /// Whether the form asks «Как правильно», which the musician may leave unknown.
    var asksBetter: Bool { self == .translation || self == .music }
}

/// Where the form was opened from: what is known there, in words the letter repeats.
struct FeedbackOrigin: Codable, Equatable, Sendable {
    var topic = FeedbackTopic.question
    /// The screen's name, «Ошибка распознавания».
    var screen: String
    /// The app's words the musician finds wrong, shown in the form and not typed.
    var quote: String?
    /// The piece and the place, «К Элизе, такты 1–8»; nil with no piece open, and then the form has no switch for it.
    var piece: String?
}

/// The one message being written (MSG-16, MSG-17). It keeps where and in what it was begun, so a message finished later, on
/// another screen or after an update, still speaks of the moment it was written about.
struct FeedbackDraft: Codable, Equatable, Sendable {
    let id: UUID
    let begun: Date
    let origin: FeedbackOrigin
    let facts: FeedbackFacts
    var topic: FeedbackTopic
    /// The topic's own field; the musician's words stay when they choose another topic.
    var words = ""
    /// How it should be, where the topic asks it.
    var better = ""
    var email = ""
    var addsPiece = false
    var addsPicture = false

    init(from origin: FeedbackOrigin, facts: FeedbackFacts, begun: Date = Date(), id: UUID = UUID()) {
        self.id = id
        self.begun = begun
        self.origin = origin
        self.facts = facts
        topic = origin.topic
    }

    /// The app's words in the first field, which then is not typed; nil where the musician writes in it.
    var quote: String? { topic == .music ? origin.quote : nil }

    /// What the first field says, as it goes.
    var text: String { (quote ?? words).trimmingCharacters(in: .whitespacesAndNewlines) }

    var address: FeedbackAddress { FeedbackAddress(typed: email) }

    /// The musician did nothing in it, so closing the form leaves no draft; a topic chosen is not yet a message.
    var isUntouched: Bool {
        [words, better, email].allSatisfy { $0.allSatisfy(\.isWhitespace) } && !addsPiece && !addsPicture
    }

    /// There is something to say, and no address in which nobody could be answered.
    var mayGo: Bool { !text.isEmpty && address != .wrong }

    /// The message as it goes, with the picture where the musician added it. The form shows every line of it (PolkaFeedbackWords).
    func message(picture: Data?) -> FeedbackMessage {
        let better = better.trimmingCharacters(in: .whitespacesAndNewlines)
        return FeedbackMessage(
            id: id, topic: topic, text: FeedbackMessage.cut(text, to: FeedbackMessage.longestText),
            app: facts.app, system: facts.system, device: facts.device, language: facts.language,
            screen: FeedbackMessage.cut(origin.screen, to: FeedbackMessage.longestLine),
            better: topic.asksBetter && !better.isEmpty ? FeedbackMessage.cut(better, to: FeedbackMessage.longestText) : nil,
            email: address == .none ? nil : FeedbackAddress.trimmed(email),
            piece: addsPiece ? origin.piece.map { FeedbackMessage.cut($0, to: FeedbackMessage.longestLine) } : nil,
            screenshot: addsPicture ? picture : nil)
    }
}
