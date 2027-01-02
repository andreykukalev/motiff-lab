import SwiftUI

/// What VoiceOver is told of the open conversation's question, whatever part of the panel is open: that its answer has begun, that it
/// is over, or what stood in its way.
struct PolkaAssistantSpoken: ViewModifier {
    @ObservedObject var desk: AssistantDesk
    @ObservedObject var conversations: AssistantConversations
    let text: UIText

    func body(content: Content) -> some View {
        content.onChange(of: desk.asked) { before, now in
            if let before, before.exchange.id != now?.exchange.id { settled(before.exchange) }
            if before?.exchange.reply == nil, now?.exchange.reply != nil, desk.askedHere != nil { announce(text["polkaPiece.assistant.begun"]) }
        }
    }

    /// The question went and is over.
    private func settled(_ asked: AssistantExchange) {
        if let note = desk.standing {
            announce(text[note])
        } else if let exchange = conversations.current?.exchanges.first(where: { $0.id == asked.id }), exchange.note != AssistantBrokenOff.stopped {
            // One that was stopped is told by the button that stopped it.
            let said = asked.reply == nil ? answered(exchange) : text[exchange.note.map(AssistantBrokenOff.line) ?? "polkaPiece.assistant.whole"]
            let toRemember = exchange.observations.map { _ in text["polkaPiece.assistant.remember"] }
            announce([exchange.done?.spoken, said, toRemember].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " "))
        }
    }

    /// An answer that came at once, or none after what the app did.
    private func answered(_ exchange: AssistantExchange) -> String? {
        exchange.reply.map { PolkaAnswerWords(answer: $0, text: text).announced(note: exchange.note) } ?? exchange.note.map { text[Self.unanswered($0)] }
    }

    /// Why there is no answer after what the app did; closed by the musician, it says only that.
    static func unanswered(_ note: String) -> String {
        note == RelayProblem.closed.note ? AssistantBrokenOff.line(note) : note
    }

    private func announce(_ words: String) {
        UIAccessibility.post(notification: .announcement, argument: words)
    }
}
