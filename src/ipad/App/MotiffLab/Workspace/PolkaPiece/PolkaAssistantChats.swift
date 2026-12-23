import SwiftUI

/// The piece's conversations with the assistant (brief 4.14.5; canvas B-132): «Новый разговор», then every one by its
/// name or first question, when it went on last and how many questions it has, the open one on `surface-selected`; a
/// touch opens it, «⋯» renames or deletes it. They are found only from their piece, which the (i) says.
struct PolkaAssistantChats: View {
    @ObservedObject var conversations: AssistantConversations
    /// The conversation whose question is on its way, which cannot be deleted before it is over.
    let waiting: String?
    let text: UIText
    let rename: (AssistantChat) -> Void
    let delete: (AssistantChat) -> Void
    /// A conversation was opened or begun: it shows in the list's place.
    let done: () -> Void
    @State private var keptShown = false

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            Button {
                conversations.startNew()
                done()
            } label: {
                Label { Text(text["polkaPiece.assistant.chats.new"]) } icon: { PolkaIcon(.plus, size: PolkaMeasure.iconMedium) }
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.polka(.main, place: .panel))
            .accessibilityIdentifier("ml-assistant-new")
            if let unread = conversations.unread { PolkaMissingLine(words: text[unread]) }
            if !conversations.chats.isEmpty {
                PolkaPanelHeading(title: text.format("polkaPiece.assistant.chats.all", String(conversations.chats.count)))
                list
            }
            kept
        }
    }

    private var list: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        return VStack(spacing: 0) {
            ForEach(conversations.chats) { chat in
                if chat.id != conversations.chats.first?.id { PolkaRule() }
                PolkaAssistantChatRow(chat: chat, open: chat.id == conversations.currentId, waits: chat.id == waiting, text: text,
                                      show: {
                                          conversations.open(chat.id)
                                          done()
                                      }, rename: { rename(chat) }, delete: { delete(chat) })
            }
        }
        .background(PolkaColor.paper)
        .clipShape(shape)
        .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth).allowsHitTesting(false) }
    }

    /// Where they are kept, behind its (i).
    private var kept: some View {
        let words = text["polkaPiece.assistant.chats.kept"]
        return VStack(alignment: .leading, spacing: 0) {
            PolkaInfoButton(detail: words, shown: $keptShown)
            if keptShown { PolkaInfoText(detail: words) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words)
    }
}

/// A conversation of the list.
struct PolkaAssistantChatRow: View {
    let chat: AssistantChat
    let open: Bool
    let waits: Bool
    let text: UIText
    let show: () -> Void
    let rename: () -> Void
    let delete: () -> Void
    @State private var more = false

    var body: some View {
        HStack(spacing: 0) {
            Button(action: show) {
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    Text(chat.title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).lineLimit(1)
                    Text(Self.line(chat, text)).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted)
                }
                .frame(maxWidth: .infinity, minHeight: PolkaMeasure.conversationRow, alignment: .leading)
                .padding(.leading, PolkaSpace.lg)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: 0))
            .accessibilityElement(children: .combine)
            .polkaSelected(open)
            moreButton
        }
        .padding(.trailing, PolkaSpace.sm)
        .background(open ? PolkaColor.surfaceSelected : Color.clear)
        .polkaOnSelected(open)
        .accessibilityIdentifier("ml-assistant-chat")
    }

    /// «Сегодня, 10:12 · 4 вопроса».
    static func line(_ chat: AssistantChat, _ text: UIText) -> String {
        [PolkaTakes.when(chat.updated, text), text.count("polkaPiece.assistant.chats.questions", chat.exchanges.count)].joined(separator: " · ")
    }

    private var moreButton: some View {
        let name = text["polkaPiece.assistant.chats.more"]
        return Button { more = true } label: {
            PolkaIcon(.more, size: PolkaMeasure.iconMedium).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle())
        .accessibilityLabel([name, chat.title].joined(separator: ". "))
        .help(name)
        .polkaPopover(isPresented: $more) {
            VStack(alignment: .leading, spacing: 0) {
                PolkaMoreItem(title: text["polkaPiece.assistant.chats.rename"], sign: .icon(.text), close: { more = false }, action: rename)
                PolkaRule(colour: PolkaColor.hair)
                PolkaMoreItem(title: text["polkaPiece.assistant.chats.delete"], sign: .icon(.trash), danger: true, close: { more = false },
                              action: delete)
                    .polkaUnavailable(waits ? text["polkaPiece.assistant.chats.delete.waits"] : nil)
            }
            .frame(minWidth: PolkaMeasure.conversationMenu)
            .fixedSize(horizontal: true, vertical: false)
        }
    }
}
