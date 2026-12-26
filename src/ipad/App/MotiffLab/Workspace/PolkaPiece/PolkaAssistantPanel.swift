import SwiftUI

/// «Ассистент», opened by «Спросить» on the notes' shelf (brief 4.14; kit rules, «Ассистент в полную силу»; canvas B-24,
/// B-04, B-132, P-03): the piece's conversation with the question's field at its foot, or the list of the piece's
/// conversations, which has none. Signing in, Pro and the consent stand before an answer in this order, and only once a
/// question is sent (E-assistant-12): in each the question waits, and only the musician sends it. The account's changes
/// are looked at here (signed in, Pro bought) and send nothing.
struct PolkaAssistantPanel: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var desk: AssistantDesk
    /// Whose model answers: chosen in «Настройки», which open over the panel.
    @ObservedObject var model: AssistantModelChoice
    let layout: PolkaPiecePanelLayout
    let account: (_ signingIn: Bool) -> Void
    /// «Указать композитора»: «Сведения о пьесе»; nil with no library behind the screen.
    let details: (() -> Void)?
    /// «Переименовать»: the screen asks the conversation's name.
    let rename: (AssistantChat) -> Void
    let close: () -> Void
    /// The list of conversations is shown in the conversation's place.
    @PolkaLeftOpen("chats") private var listing
    @EnvironmentObject private var player: Account
    @EnvironmentObject private var windows: PolkaAccountWindows
    @Environment(\.polkaPanelLeft) private var left

    /// What scrolls to the panel's top as its content changes.
    private static let top = "top"

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, account: @escaping (_ signingIn: Bool) -> Void, details: (() -> Void)?,
         rename: @escaping (AssistantChat) -> Void, close: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        desk = session.tools.assistant.desk
        model = session.tools.assistant.consent.model
        self.layout = layout
        self.account = account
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

    /// What stands between the question and its answer now; nil while the list is shown.
    private var gate: AssistantRecovery? {
        listing ? nil : desk.standing.map(AssistantRecovery.of)
    }

    var body: some View {
        ScrollViewReader { scroll in
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.assistant"], icon: .ask, brassIcon: true, row: row, text: text,
                                close: close, left: assistant.clearShown) {
                content(scroll).id(Self.top)
                    .onChange(of: listing) { _, now in
                        guard now else { return }
                        // A conversation opened from the list begins at what is new in it.
                        left?.last = nil
                        scroll.scrollTo(Self.top, anchor: .top)
                    }
            } footer: {
                foot
            }
        }
        .task { await desk.opened(relay) }
        .task(id: model.source) { await parts.consent.refresh() }
        .task { await assistant.loadConversations() }
        .onChange(of: Self.signedIn(player.player, expired: player.signInExpired)) { _, now in
            if now == nil { check() } else { Task { await desk.opened(relay) } }
        }
        // The same account signed in again, where the API refused the sign-in the iPad held: the account did not change.
        .onChange(of: windows.welcome) { _, _ in Task { await desk.opened(relay) } }
        .onChange(of: model.standing) { _, _ in Task { await desk.opened(relay) } }
        .onChange(of: selection.selection) { _, _ in desk.placeChanged() }
        // A container of its own, else its id takes the place of the panel's (as PolkaToolsPanel).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-assistant")
    }

    private var row: some View {
        PolkaAssistantRow(session: session, selection: selection, desk: desk, conversations: parts.conversations, listing: $listing)
    }

    @ViewBuilder private func content(_ scroll: ScrollViewProxy) -> some View {
        if listing {
            PolkaAssistantChats(conversations: parts.conversations, waiting: desk.asked?.chat.id, text: text, rename: rename,
                                delete: assistant.delete) {
                listing = false
            }
        } else {
            PolkaAssistantConversation(session: session, desk: desk, conversations: parts.conversations, consent: parts.consent,
                                       observationCards: parts.observationCards, account: account, details: details, check: check, send: send, scroll: scroll)
        }
    }

    /// The field; the consent's two buttons in its place, and nothing where the musician must sign in first (B-24k,
    /// B-24d): the question then shows above.
    @ViewBuilder private var foot: some View {
        if gate == .consent {
            PolkaAssistantFootGround {
                AssistantConsentButtons(text: text, agree: { Task { await desk.agree() } }, notNow: desk.notNow)
            }
        } else if !listing, gate != .signIn {
            PolkaAssistantFoot(session: session, selection: selection, desk: desk, conversations: parts.conversations, send: send)
        }
    }

    private func check() {
        Task { await desk.check(relay) }
    }

    private func send() {
        assistant.send(through: relay)
    }
}

/// What a panel's foot stands on: `paper` under a `line` rule, over the keyboard when it is up.
struct PolkaAssistantFootGround<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PolkaColor.paper)
            .overlay(alignment: .top) { PolkaRule() }
            .polkaAboveKeyboard()
    }
}

/// The panel's row: what the next question is about, a touch of which chooses between the place and the whole piece, and
/// «Разговоры: 2», which opens their list. Over the list, whose piece it is (B-132).
struct PolkaAssistantRow: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var desk: AssistantDesk
    @ObservedObject var conversations: AssistantConversations
    @Binding var listing: Bool
    @State private var choosing = false

    private var text: UIText { session.text }

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            if listing {
                PolkaPanelPlaceWords(place: PolkaPanelPlace(name: text.format("polkaPiece.assistant.piece", session.score.piece?.title ?? session.piece.title),
                                                            handwritten: false, bars: "", swatch: false))
                    .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
            } else {
                about
                Spacer(minLength: 0)
                if !conversations.chats.isEmpty { chats }
            }
        }
        .padding(.leading, PolkaSpace.lg)
        .padding(.trailing, PolkaSpace.sm)
        .frame(minHeight: PolkaSize.panelContext)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { PolkaRule() }
    }

    private var about: some View {
        let shown = PolkaPieceAssistant(session).about
        return Button { choosing.toggle() } label: {
            HStack(spacing: PolkaSpace.sm) {
                PolkaPanelPlaceWords(place: shown)
                if selection.selection != nil { PolkaIcon(.down, size: PolkaMeasure.iconSmall) }
            }
            .frame(minHeight: PolkaSize.panelContext)
        }
        .buttonStyle(PolkaPressStyle())
        // With no place chosen there is nothing to choose between.
        .allowsHitTesting(selection.selection != nil)
        .accessibilityLabel(shown.said)
        .accessibilityHint(selection.selection == nil ? "" : text["polkaPiece.assistant.about.choose"])
        .accessibilityRemoveTraits(selection.selection == nil ? .isButton : [])
        .accessibilityIdentifier("ml-assistant-about")
        .polkaPopover(isPresented: $choosing) { choice }
    }

    @ViewBuilder private var choice: some View {
        if let chosen = selection.selection {
            let place = session.panelPlace(chosen)
            let whole = desk.scope.isWholePiece(chosen)
            VStack(spacing: PolkaSpace.xs) {
                PolkaChoiceRow(title: place.name, detail: place.bars.isEmpty ? nil : place.bars, chosen: !whole) { choose(wholePiece: false) }
                    .accessibilityLabel(place.said)
                PolkaChoiceRow(title: text["polkaPiece.assistant.aboutPiece"], detail: nil, chosen: whole) { choose(wholePiece: true) }
            }
            .frame(width: PolkaMeasure.conversationMenu)
        }
    }

    private func choose(wholePiece: Bool) {
        choosing = false
        desk.choose(wholePiece: wholePiece, selection: selection.selection)
    }

    private var chats: some View {
        let count = String(conversations.chats.count)
        return Button { listing = true } label: {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.list, size: PolkaMeasure.iconSmall)
                Text(text.format("polkaPiece.assistant.chats", count)).polkaText(PolkaType.labelSm).lineLimit(1)
            }
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle())
        .fixedSize()
        .accessibilityLabel(text.format("polkaPiece.assistant.chats.spoken", count))
        .accessibilityIdentifier("ml-assistant-chats")
    }
}
