import SwiftUI

/// What the app did by the musician's words, under their question (canvas B-24e): its own line, no source, since nothing
/// here is an answer, and «Вернуть как было» while what was done can still go back; then, where it could not, why.
struct PolkaAssistantDone: View {
    @ObservedObject var acts: PolkaAssistantActs
    /// The question's exchange.
    let question: String
    let done: SaidWords
    /// Another question is on its way, and may be changing the same.
    let busy: Bool
    let text: UIText

    var body: some View {
        PolkaAssistantCard {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                PolkaAssistantLine(words: done.shown).accessibilityLabel(done.spoken)
                    .accessibilityValue(acts.backs[question] == .done ? words(.done) : "")
                switch acts.backs[question] {
                case .offered:
                    VStack(spacing: 0) {
                        PolkaRule()
                        PolkaAssistantActionButton(title: text["polkaPiece.assistant.back"], icon: .loop, action: takeBack)
                            .polkaUnavailable(busy ? text["polkaPiece.assistant.send.busy"] : nil)
                            .accessibilityIdentifier("ml-assistant-back")
                    }
                case .refused:
                    PolkaAssistantLine(words: words(.refused), style: PolkaType.caption, colour: PolkaColor.textMuted)
                case .done, nil:
                    EmptyView()
                }
            }
        }
    }

    private func words(_ back: PolkaAssistantActs.Back) -> String {
        text[back == .done ? "polkaPiece.assistant.back.done" : "polkaPiece.assistant.back.refused"]
    }

    private func takeBack() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        Task {
            await acts.takeBack(question)
            if let went = acts.backs[question] { UIAccessibility.post(notification: .announcement, argument: words(went)) }
        }
    }
}
