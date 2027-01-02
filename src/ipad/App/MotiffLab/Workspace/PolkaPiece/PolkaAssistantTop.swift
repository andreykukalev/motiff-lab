import SwiftUI

/// What stands under the assistant's header and never scrolls (behavior.md, part 9, «Ассистент»; canvas B-04, B-24, B-132): «Готовые
/// ответы» and «Разговор»; under them, over the ready answers, what they are about, and over the conversation «Новый разговор»
/// with the list of the piece's conversations, once it has one.
struct PolkaAssistantTop: View {
    let session: PolkaPieceSession
    let selection: SelectionModel
    let desk: AssistantDesk
    @ObservedObject var tabs: AssistantTabs
    @ObservedObject var conversations: AssistantConversations
    /// The list of conversations shows in the conversation's place.
    @Binding var listing: Bool
    let startNew: () -> Void

    private var text: UIText { session.text }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaAssistantMeasure.gap) {
            PolkaSegments(name: text["polkaPiece.assistant"],
                          options: [PolkaOption(value: AssistantTab.ready, title: text["polkaPiece.assistant.tab.ready"]),
                                    PolkaOption(value: AssistantTab.talk, title: text["polkaPiece.assistant.tab.talk"])],
                          selection: Binding(get: { @MainActor in tabs.open }, set: { @MainActor in tabs.show($0) }))
                .accessibilityIdentifier("ml-assistant-tabs")
            if tabs.open == .ready {
                PolkaAssistantAbout(session: session, selection: selection, desk: desk)
            } else if !conversations.chats.isEmpty {
                talks
            }
        }
        .padding(.horizontal, PolkaSpace.md)
        .padding(.top, PolkaAssistantMeasure.gap)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PolkaColor.paper)
    }

    private var talks: some View {
        HStack(spacing: PolkaSpace.sm) {
            Button(action: startNew) {
                Label { Text(text["polkaPiece.assistant.chats.new"]) } icon: { PolkaIcon(.plus, size: PolkaMeasure.iconMedium) }
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.polka(.normal))
            .accessibilityIdentifier("ml-assistant-new")
            let all = text.format("polkaPiece.assistant.chats.spoken", String(conversations.chats.count))
            Button { listing.toggle() } label: {
                HStack(spacing: PolkaSpace.sm) {
                    PolkaIcon(.list, size: PolkaMeasure.iconMedium)
                    Text(String(conversations.chats.count)).polkaText(PolkaType.label)
                }
                .padding(.horizontal, PolkaAssistantMeasure.inset)
                .frame(minHeight: PolkaSize.control)
            }
            .buttonStyle(PolkaAssistantListStyle(open: listing))
            .polkaSelected(listing)
            .accessibilityLabel(all)
            .accessibilityHint(listing ? text["polkaPiece.assistant.toChat.spoken"] : "")
            .help(all)
            .accessibilityIdentifier("ml-assistant-chats")
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The button of the list beside «Новый разговор»: in the same frame, `on` while the list is open.
private struct PolkaAssistantListStyle: PolkaPressable {
    let open: Bool

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        label
            .foregroundStyle(PolkaColor.ink)
            .polkaFace(on: open, pressed: state.pressed, line: PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth,
                       in: RoundedRectangle(cornerRadius: PolkaRadius.md))
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }
}
