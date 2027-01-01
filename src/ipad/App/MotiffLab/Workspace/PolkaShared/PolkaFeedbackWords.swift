import Foundation

/// The form's words for what a message holds (`FeedbackDraft`, decision record 0055).
extension FeedbackTopic {
    /// The key of the tile's name.
    var name: String { "polkaFeedback.topic.\(rawValue)" }
    /// The key of the name of the topic's own field.
    var field: String { "polkaFeedback.field.\(rawValue)" }
}

extension FeedbackDraft {
    /// «Уйдёт вместе с текстом»: every line that goes beside the text, in the form's order. The picture has its own row.
    func goes(_ text: UIText) -> [String] {
        let message = message(picture: nil)
        return [
            text.format("polkaFeedback.goes.pair", message.app, message.system),
            text.format("polkaFeedback.goes.pair", message.device, message.language),
            text.format("polkaFeedback.goes.screen", message.screen),
            message.piece,
            message.email.map { text.format("polkaFeedback.goes.email", $0) },
        ].compactMap { $0 }
    }
}
