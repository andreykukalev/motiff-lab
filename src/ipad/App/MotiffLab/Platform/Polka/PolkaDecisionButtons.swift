import SwiftUI

/// A card's question answered (canvas B-24d, B-24h): what refuses at the left in its own width, what does it at the right with a
/// tick, over the rest of the row; one under the other where large text leaves no room for both.
struct PolkaDecisionButtons: View {
    let refuse: PolkaAction
    let accept: PolkaAction
    /// What VoiceOver says of `accept`; nil: its title.
    var acceptSpoken: String?
    /// Whether there is nothing to accept yet.
    var waits = false
    /// The start of the buttons' identifiers, before "-no" and "-yes".
    let id: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) {
                refuseButton()
                acceptButton
            }
            VStack(spacing: PolkaSpace.sm) {
                refuseButton(over: .infinity)
                acceptButton
            }
        }
    }

    private func refuseButton(over width: CGFloat? = nil) -> some View {
        Button(action: refuse.perform) { Text(refuse.title).lineLimit(1).frame(maxWidth: width) }
            .buttonStyle(.polka(.normal))
            .accessibilityIdentifier(id + "-no")
    }

    private var acceptButton: some View {
        Button(action: accept.perform) {
            Label { Text(accept.title).lineLimit(1) } icon: { PolkaIcon(.check, size: PolkaMeasure.iconMedium) }
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.polka(.main))
        .disabled(waits)
        .accessibilityLabel(acceptSpoken ?? accept.title)
        .accessibilityIdentifier(id + "-yes")
    }
}
