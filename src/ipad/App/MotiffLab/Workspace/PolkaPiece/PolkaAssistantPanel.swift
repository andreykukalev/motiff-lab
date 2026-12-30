import SwiftUI

/// «Ассистент», opened from the notes' shelf (brief 4.14; instruction of 29 December, part 5, «Ассистент: один каркас»; canvas
/// B-04, B-24…B-24l, B-132, NE-24): one frame in every state. On white at the top its name, the conversations and what the
/// question is about; on sand in the middle, which alone scrolls, the ready questions, the conversation or their list; on white
/// at the foot the question's field, always in the same place. Signing in, Pro and the consent stand before an answer in this
/// order, and only once a question is sent (E-assistant-12): in each the question waits, and only the musician sends it. The
/// account's changes are looked at here (signed in, Pro bought) and send nothing.
struct PolkaAssistantPanel: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var desk: AssistantDesk
    /// Whose model answers: chosen in «Настройки», which open over the panel.
    @ObservedObject var model: AssistantModelChoice
    let layout: PolkaPiecePanelLayout
    let open: (PolkaAssistantLinks.Way) -> Void
    /// «Указать композитора»: «Сведения о пьесе»; nil with no library behind the screen.
    let details: (() -> Void)?
    /// «Переименовать»: the screen asks the conversation's name.
    let rename: (AssistantChat) -> Void
    let close: () -> Void
    /// The list of conversations is shown in the conversation's place.
    @PolkaLeftOpen("chats") private var listing
    /// The ready questions are shown in the conversation's place («Готовые вопросы» over the field).
    @PolkaLeftOpen("ready") private var choosing
    @ObservedObject var conversations: AssistantConversations
    @EnvironmentObject private var player: Account
    @EnvironmentObject private var windows: PolkaAccountWindows
    @Environment(\.polkaPanelLeft) private var left

    /// What scrolls to the panel's top as its content changes.
    private static let top = "top"

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, open: @escaping (PolkaAssistantLinks.Way) -> Void, details: (() -> Void)?,
         rename: @escaping (AssistantChat) -> Void, close: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        desk = session.tools.assistant.desk
        model = session.tools.assistant.consent.model
        conversations = session.tools.assistant.conversations
        self.layout = layout
        self.open = open
        self.details = details
        self.rename = rename
        self.close = close
    }

    /// Who is signed in; nil too while their sign-in has expired, so that the same player signed in again is a change.
    static func signedIn(_ player: String?, expired: Bool) -> String? {
        expired ? nil : player
    }

    private var text: UIText { session.text }
    private var assistant: PolkaPieceAssistant { PolkaPieceAssistant(session) }
    private var parts: AssistantController { session.tools.assistant }
    private var relay: AssistantRelay { player.assistant.answered(by: model.route) }

    /// What stands under the panel's title: «Все разговоры», once there is one, but over their list.
    private var card: PolkaPanelCard {
        guard !listing, !conversations.chats.isEmpty else { return PolkaPanelCard() }
        let title = text.format("polkaPiece.assistant.chats.spoken", String(conversations.chats.count))
        return PolkaPanelCard(more: PolkaPanelCard.More(title: title, icon: .list, id: "ml-assistant-chats") { listing = true })
    }

    var body: some View {
        ScrollViewReader { scroll in
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.assistant"], icon: .ask, card: card,
                                row: PolkaAssistantAbout(session: session, selection: selection, desk: desk, listing: $listing), text: text,
                                close: close, left: assistant.clearShown) {
                content(scroll).id(Self.top)
                    .onChange(of: listing) { _, now in
                        guard now else { return }
                        // A conversation opened from the list begins at what is new in it.
                        left?.last = nil
                        scroll.scrollTo(Self.top, anchor: .top)
                    }
                    .onChange(of: choosing) { _, now in if now { scroll.scrollTo(Self.top, anchor: .top) } }
            } footer: {
                foot
            }
        }
        .task { await desk.opened(relay) }
        .task(id: model.source) { await parts.consent.refresh() }
        .task { await assistant.loadConversations() }
        .task(id: assistant.place) { await assistant.readReady() }
        .onChange(of: Self.signedIn(player.player, expired: player.signInExpired)) { _, now in
            if now == nil { check() } else { Task { await desk.accountChanged(relay) } }
        }
        // The same account signed in again, where the API refused the sign-in the iPad held: the account did not change.
        .onChange(of: windows.welcome) { _, _ in Task { await desk.accountChanged(relay) } }
        .onChange(of: model.standing) { _, _ in Task { await desk.accountChanged(relay) } }
        .onChange(of: selection.selection) { _, _ in desk.placeChanged() }
        // A container of its own, else its id takes the place of the panel's (as PolkaToolsPanel).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-assistant")
    }

    @ViewBuilder private func content(_ scroll: ScrollViewProxy) -> some View {
        if listing {
            PolkaAssistantChats(conversations: conversations, waiting: desk.asked?.chat.id, text: text, rename: rename,
                                delete: assistant.delete) {
                choosing = false
                listing = false
            }
        } else {
            PolkaAssistantConversation(session: session, desk: desk, conversations: conversations, ready: parts.ready, consent: parts.consent,
                                       observationCards: parts.observationCards, choosing: $choosing, open: open, details: details,
                                       check: check, send: send, scroll: scroll)
        }
    }

    private var foot: some View {
        PolkaAssistantFoot(session: session, selection: selection, desk: desk, conversations: conversations, ready: parts.ready,
                           listing: listing, choosing: $choosing, check: check, whatPro: { open(.settings(.account)) }, send: send)
    }

    private func check() {
        Task { await desk.check(relay) }
    }

    private func send() {
        choosing = false
        listing = false
        assistant.send(through: relay)
    }
}
