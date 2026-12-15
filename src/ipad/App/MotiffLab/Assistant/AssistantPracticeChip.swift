import SwiftUI

/// An answer's action chip (0018 «Answers that act»): the suggested practice in the engine's words, which a tap sets on
/// the score and the transport behind the conversation.
struct AssistantPracticeChip: View {
    let offer: AssistantPracticeOffer
    let practise: () -> Void

    var body: some View {
        Button(action: practise) {
            HStack(spacing: CGFloat.ds("s-1")) {
                Icon(name: "loop", size: CGFloat.ds("icon-s"))
                Text(offer.label).lineLimit(2).multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(DSChipStyle())
        .accessibilityLabel(offer.label)
    }
}
