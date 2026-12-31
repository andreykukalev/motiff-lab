import SwiftUI

/// A card's question answered (canvas B-24d, B-24h): what refuses at the left, what does it at the right with a tick, one size
/// (kit rules, «Ассистент в полную силу»); one under the other where large text leaves no room for both.
struct PolkaDecisionButtons: View {
    let refuse: PolkaAction
    let accept: PolkaAction
    /// What VoiceOver says of `accept`; nil: its title.
    var acceptSpoken: String?
    /// The sign of `refuse` where it does something of its own («Удалить» of a note, B-67).
    var refuseSign: PolkaIconName?
    /// Whether there is nothing to accept yet.
    var waits = false
    /// The start of the buttons' identifiers, before "-no" and "-yes".
    let id: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) { buttons }
            VStack(spacing: PolkaSpace.sm) { buttons }
        }
    }

    @ViewBuilder private var buttons: some View {
        Button(action: refuse.perform) {
            HStack(spacing: PolkaSpace.sm) {
                if let refuseSign { PolkaIcon(refuseSign, size: PolkaMeasure.iconMedium) }
                Text(refuse.title).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
            .buttonStyle(.polka(.normal))
            .accessibilityIdentifier(id + "-no")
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
