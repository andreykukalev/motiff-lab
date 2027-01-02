import SwiftUI

/// «Ассистент», opened from the notes' shelf (brief 4.14; behavior.md, part 9, «Ассистент»; canvas B-04, B-24…B-24l, B-132, NE-24):
/// one frame in every state, in two parts the musician alone changes (`AssistantTabs`): «Готовые ответы», the app's own, and
/// «Разговор», with the question's field at its foot, always in the same place. Only the middle scrolls: the ready questions or an
/// answer, the conversation or the list of them. Signing in, Pro and the consent stand before an answer in this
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
    /// Opens the sheet of a bar's chord in the panel's place; nil in a draft, whose chords are not the piece's.
    let correct: ((Int) -> Void)?
    /// «Переименовать»: the screen asks the conversation's name.
    let rename: (AssistantChat) -> Void
    let close: () -> Void
    /// The list of conversations is shown in the conversation's place.
    @PolkaLeftOpen("chats") private var listing
    @ObservedObject var tabs: AssistantTabs
    @ObservedObject var conversations: AssistantConversations
    @EnvironmentObject private var player: Account
    @EnvironmentObject private var windows: PolkaAccountWindows
    @Environment(\.polkaPanelLeft) private var left

    /// What scrolls to the panel's top as its content changes.
    private static let top = "top"

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, open: @escaping (PolkaAssistantLinks.Way) -> Void, details: (() -> Void)?,
         correct: ((Int) -> Void)?, rename: @escaping (AssistantChat) -> Void, close: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        desk = session.tools.assistant.desk
        model = session.tools.assistant.consent.model
        tabs = session.tools.assistant.tabs
        conversations = session.tools.assistant.conversations
        self.layout = layout
        self.open = open
        self.details = details
        self.correct = correct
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

    /// The list of conversations is in the middle: a list of none never is.
    private var lists: Bool { tabs.open == .talk && listing && !conversations.chats.isEmpty }

    var body: some View {
        ScrollViewReader { scroll in
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.assistant"], icon: nil, flush: true, row: top, text: text,
                                close: close, left: assistant.clearShown) {
                content(scroll).padding(PolkaSpace.md).id(Self.top)
                    // The last one deleted: the next one begun shows itself, not the list again.
                    .onChange(of: conversations.chats.isEmpty) { _, none in if none { listing = false } }
                    .onChange(of: lists) { _, now in if now { leavesConversation(scroll) } }
                    .onChange(of: tabs.open) { _, now in if now == .ready { leavesConversation(scroll) } }
            } footer: {
                if tabs.open == .talk, !lists { foot }
            }
        }
        .modifier(PolkaAssistantSpoken(desk: desk, conversations: conversations, text: text))
        .task { await desk.opened(relay) }
        .task(id: model.source) { await parts.consent.refresh() }
        .task { await assistant.loadConversations() }
        .task(id: assistant.places) { await assistant.readReady() }
        .onChange(of: Self.signedIn(player.player, expired: player.signInExpired)) { _, now in
            if now == nil { check() } else { Task { await desk.accountChanged(relay) } }
        }
        // The same account signed in again, where the API refused the sign-in the iPad held: the account did not change.
        .onChange(of: windows.welcome) { _, _ in Task { await desk.accountChanged(relay) } }
        .onChange(of: model.standing) { _, _ in Task { await desk.accountChanged(relay) } }
        // A container of its own, else its id takes the place of the panel's (as PolkaToolsPanel).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-assistant")
    }

    private var top: some View {
        PolkaAssistantTop(session: session, selection: selection, desk: desk, tabs: tabs, conversations: conversations, listing: $listing) {
            conversations.startNew()
            assistant.begin()
            listing = false
        }
    }

    @ViewBuilder private func content(_ scroll: ScrollViewProxy) -> some View {
        if tabs.open == .ready {
            PolkaAssistantReady(session: session, ready: parts.ready, details: details, correct: correct) {
                listing = false
                Task { await assistant.discuss() }
            } toTop: {
                scroll.scrollTo(Self.top, anchor: .top)
            }
        } else if lists {
            PolkaAssistantChats(conversations: conversations, waiting: desk.asked?.chat.id, text: text, rename: rename,
                                delete: assistant.delete) { another in
                if another { assistant.begin() }
                listing = false
            }
        } else {
            PolkaAssistantConversation(session: session, desk: desk, conversations: conversations, consent: parts.consent,
                                       observationCards: parts.observationCards, open: open, details: details, check: check, send: send, scroll: scroll)
        }
    }

    private var foot: some View {
        PolkaAssistantFoot(session: session, selection: selection, desk: desk, conversations: conversations, check: check,
                           whatPro: { open(.settings(.account)) }, send: send)
    }

    /// Something else is in the middle, from its top; the conversation begins at what is new in it when it is back.
    private func leavesConversation(_ scroll: ScrollViewProxy) {
        left?.last = nil
        scroll.scrollTo(Self.top, anchor: .top)
    }

    private func check() {
        Task { await desk.check(relay) }
    }

    private func send() {
        assistant.send(through: relay)
    }
}
