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
    /// A conversation was opened or begun, `another` than the one before: it shows in the list's place.
    let done: (_ another: Bool) -> Void
    @PolkaLeftOpen("kept") private var keptShown

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            Button {
                conversations.startNew()
                done(true)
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
                                          let another = chat.id != conversations.currentId
                                          conversations.open(chat.id)
                                          done(another)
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
        .accessibilityIdentifier("ml-assistant-chat")
    }

    /// «сегодня, 10:12 · 4 вопроса», «вчера · 2 вопроса», «12 декабря · 6 вопросов» (B-132): the time only where it tells today's apart.
    static func line(_ chat: AssistantChat, now: Date = Date(), calendar: Calendar = .current, _ text: UIText) -> String {
        [when(chat.updated, now: now, calendar: calendar, text), text.count("polkaPiece.assistant.chats.questions", chat.exchanges.count)].joined(separator: " · ")
    }

    private static func when(_ date: Date, now: Date, calendar: Calendar, _ text: UIText) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return PolkaTakes.when(date, now: now, calendar: calendar, text).lowercased() }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return text["polkaPiece.assistant.chats.yesterday"]
        }
        return text.day(date, now: now, zone: calendar.timeZone)
    }

    private var moreButton: some View {
        PolkaRowMenu(name: text["polkaPiece.assistant.chats.more"], of: chat.title) { close in
            PolkaMoreItem(title: text["polkaPiece.assistant.chats.rename"], sign: .icon(.text), close: close, action: rename)
            PolkaRule(colour: PolkaColor.hair)
            PolkaMoreItem(title: text["polkaPiece.assistant.chats.delete"], sign: .icon(.trash), danger: true, close: close, action: delete)
                .polkaUnavailable(waits ? text["polkaPiece.assistant.chats.delete.waits"] : nil)
        }
    }
}
