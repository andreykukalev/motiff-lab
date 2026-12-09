import SwiftUI

/// The full assistant (#582 item 17.1; every Ask opens it since version 0.6.3): a side panel beside the score, which gives
/// it room rather than covering it. Its head names it and holds the piece's conversations, a new one and Close; under it
/// the consent before the first question, else the conversation, with the question on its way and what is happening to
/// it; at its foot why nothing may be asked now, with what to do (sign in, try again), what the question looks at and
/// the field with Send. The chat's interaction model is AskFlow's (the panel closes only by its button) and the panel
/// keeps clear of the keyboard (KeyboardRoom).
struct AssistantPanel: View {
    @ObservedObject var assistant: AssistantController
    let text: UIText
    /// The selection, and its chip's words ("This selection · bars 3–4"); nil for none, when only the whole piece is offered.
    let selection: ScoreSelection?
    let label: String?
    let ask: (String) -> Void
    /// An answer's link, action or question to ask next tapped: a question is asked here, the rest the screen behind the
    /// panel takes; the conversation stays.
    let act: (AnswerAction) -> Void
    @State private var flow = AskFlow(surface: .panel)
    @EnvironmentObject private var account: Account

    private var whole: Bool { assistant.scope.isWholePiece(selection) }
    private var canAsk: Bool { !assistant.busy && !AssistantRecovery.stopsAsking(assistant.standing) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            Rectangle().fill(Color.ds("hairline")).frame(height: 1)
            if assistant.listShown {
                AssistantChatList(assistant: assistant, text: text)
            } else if !assistant.consentGiven {
                ScrollView { AssistantConsent(text: text, again: assistant.consentAskedAgain) { assistant.consent($0) }.padding(CGFloat.ds("s-4")) }
            } else {
                conversation
                foot
            }
        }
        .background(Color.ds("surface"))
        .keyboardRoom()
        // The question typed before the panel was laid out anew (a rotation, Split View, r-1) or closed (v1.5, answer 16)
        // is still there.
        .onAppear {
            flow.apply(.open)
            flow.apply(.type(assistant.unsentInPanel))
        }
        .onChange(of: flow.draft) { _, typed in assistant.keepUnsent(typed) }
        // What the API says the player may do, asked again once they sign in or out.
        .task(id: account.player) { await assistant.check(account.assistant) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["padAssistant.title"])
    }

    /// A question to ask next is asked here; the rest goes to the screen behind.
    private func answered(_ action: AnswerAction) {
        if case let .ask(question) = action { ask(question) } else { act(action) }
    }

    private var head: some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            Text(text["padAssistant.title"]).overline().frame(maxWidth: .infinity, alignment: .leading)
            // The piece's conversations, kept on this iPad (#582 item 17.1).
            Button {
                assistant.listShown.toggle()
            } label: {
                Text(text["padAssistant.conversations"]).dsType(.label).padding(.horizontal, CGFloat.ds("s-2")).frame(height: 32)
            }
            .buttonStyle(BarActionStyle(on: assistant.listShown))
            .accessibilityAddTraits(assistant.listShown ? .isSelected : [])
            Button {
                assistant.startNew()
            } label: {
                Icon(name: "plus").frame(width: 32, height: 32)
            }
            .buttonStyle(BarActionStyle())
            .accessibilityLabel(text["padAssistant.new"])
            Button {
                flow.apply(.close)
                assistant.close()
            } label: {
                Icon(name: "close").frame(width: 32, height: 32)
            }
            .buttonStyle(BarActionStyle())
            .accessibilityLabel(text["drawer.close"])
        }
        .padding(.leading, CGFloat.ds("s-4"))
        .padding(.trailing, CGFloat.ds("s-2"))
        .padding(.vertical, CGFloat.ds("s-2"))
    }

    private var conversation: some View {
        let exchanges = assistant.current?.exchanges ?? []
        // A new answer from its start, unless the player has scrolled up (ChatFollow); the question on its way always.
        let pending = assistant.pendingShown
        return FollowingScroll(newest: pending == nil ? exchanges.last?.id : "pending", asked: pending != nil) {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
                if exchanges.isEmpty, pending == nil { empty }
                ForEach(exchanges) { exchange in
                    AssistantExchangeView(exchange: exchange, text: text, enabled: canAsk, signIn: signIn, retry: {
                        if let question = assistant.forget(exchange) { ask(question) }
                    }, act: answered)
                    .id(exchange.id)
                    // The drafts its tool calls made, with «Помощник правит ноты» (#582 item 17.3).
                    ForEach(exchange.drafts ?? []) { draft in
                        AssistantDraftCard(draft: draft, text: text, busy: assistant.busy) {
                            Task { await assistant.accept(draft) }
                        } cancel: {
                            assistant.cancel(draft)
                        } undo: {
                            Task { await assistant.undo(draft) }
                        }
                    }
                }
                if let pending {
                    AssistantPendingView(question: pending, phase: assistant.phase, text: text).id("pending")
                }
            }
            .padding(CGFloat.ds("s-4"))
            .frame(maxWidth: .infinity, alignment: .leading)
            // A press on the panel's own ground puts the keyboard away; the panel stays.
            .background(Color.clear.contentShape(Rectangle()).onTapGesture { flow.apply(.blur) })
        }
        .scrollDismissesKeyboard(.never)
    }

    /// Before the first question: what it does, and three questions to ask about what it looks at.
    private var empty: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            Text(text["mentor.empty"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .top) {
                ForEach(suggestions, id: \.self) { suggestion in
                    Button(suggestion) { ask(suggestion) }
                        .buttonStyle(DSChipStyle())
                        .disabled(!canAsk)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(text["ask.suggestions"])
        }
    }

    /// Three questions to ask here, as the web app offers them: about the passage, or about the whole piece.
    private var suggestions: [String] {
        whole
            ? [text["ask.suggest.start"], text["ask.suggest.climax"], text["ask.suggest.form"]]
            : [text["ask.suggest.harmony"], text["ask.suggest.practise"], text["ask.suggest.returns"]]
    }

    private var foot: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            // Why nothing may be asked now, said before anything is typed (the lead's decision 3).
            if let standing = assistant.standing, AssistantRecovery.stopsAsking(standing) {
                AssistantProblemLine(note: standing, text: text, enabled: !assistant.checking, signIn: signIn) {
                    Task { await assistant.check(account.assistant) }
                }
            } else {
                Text(text["mentor.sentNote"]).dsType(.caption).foregroundStyle(Color.ds("ink-3"))
            }
            HStack(spacing: CGFloat.ds("s-2")) {
                if let label {
                    Button(label) { Task { await assistant.pickShowingBars(wholePiece: false, selection: selection) } }
                        .buttonStyle(DSChipStyle(on: !whole))
                        .accessibilityAddTraits(!whole ? .isSelected : [])
                }
                Button(text["ask.wholePiece"]) { Task { await assistant.pickShowingBars(wholePiece: true, selection: selection) } }
                    .buttonStyle(DSChipStyle(on: whole))
                    .accessibilityAddTraits(whole ? .isSelected : [])
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(text["ask.scope"])
            AskInputRow(flow: $flow, text: text, enabled: canAsk, send: ask)
            Button(text["mentor.withdraw"]) { assistant.consent(false) }
                .dsType(.caption)
                .foregroundStyle(Color.ds("ink-3"))
        }
        .padding(CGFloat.ds("s-4"))
        .background(Color.ds("surface-2"))
    }

    private func signIn() {
        Task { await account.signIn() }
    }
}

/// The question on its way and what is happening to it (the API answers a turn whole, so this is the wait's one state:
/// sending, the assistant answering, looking in the score).
struct AssistantPendingView: View {
    let question: String
    let phase: AssistantPhase
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            Text(question).dsType(.bodyStrong)
            AssistantPhaseLine(phase: phase, text: text)
        }
        .padding(CGFloat.ds("s-3"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ds("surface-2"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
        .accessibilityElement(children: .combine)
    }
}

/// What is happening to the question on its way, with a spinner; "Sending…" until the turn has gone.
struct AssistantPhaseLine: View {
    let phase: AssistantPhase
    let text: UIText

    var body: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            ProgressView().controlSize(.small).tint(Color.ds("ink-2"))
            Text(text[phase.key ?? "padAssistant.sending"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
        }
    }
}

/// Why a question got no answer, or why none may be asked now, with what to do about it: Sign in, or Try again (no
/// connection, the server's or the model's error); the Pro gate in plum, as the API reports it.
struct AssistantProblemLine: View {
    let note: String
    let text: UIText
    var enabled = true
    let signIn: () -> Void
    let retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(text[AssistantRecovery.shown(note)])
                .dsType(.caption)
                .foregroundStyle(Color.ds(AssistantRecovery.isPro(note) ? "plum" : "ink-2"))
                .fixedSize(horizontal: false, vertical: true)
            switch AssistantRecovery.of(note) {
            case .signIn:
                Button(text["settings.signIn"], action: signIn)
                    .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
            case .retry:
                Button(text["padAssistant.retry"], action: retry)
                    .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                    .disabled(!enabled)
            case .nothing:
                EmptyView()
            }
        }
    }
}

/// A question and its answer: the answer's words with each fact it cites in the engine's words, what opens something as a
/// link (`AnswerLink`, the Assistant links: a tap opens its card after the word's sentence and rings its place in the notes), and
/// under it the actions and the questions to ask next (`AnswerActionsRow`); or why there is no answer and what to do.
struct AssistantExchangeView: View {
    let exchange: AssistantExchange
    let text: UIText
    /// Whether Try again may ask now (nothing else on its way).
    var enabled = true
    var signIn: () -> Void = {}
    var retry: () -> Void = {}
    /// Whether the screen behind takes the answer's actions on the score, the Reference and the map (not in a draft,
    /// where only a question to ask next is taken).
    var acts = true
    /// A link's way on, an action or a question to ask next tapped.
    var act: (AnswerAction) -> Void = { _ in }
    /// The link whose card is open, by its piece; nil for none.
    @State private var opened: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            Text(exchange.question).dsType(.bodyStrong)
            Text(exchange.scope).dsType(.caption).foregroundStyle(Color.ds("ink-3"))
            if let note = exchange.note {
                AssistantProblemLine(note: note, text: text, enabled: enabled, signIn: signIn, retry: retry)
            } else {
                Text(text[exchange.fallback ? "mentor.engineFacts" : "mentor.interpretation"]).overline()
                // Why the model's answer was not shown, in words (v1.2, assistant option A item 4).
                if let reason = exchange.reasonKey {
                    Text(text[reason]).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
                }
                let words = AnswerText.split(exchange.answer, opened: opened)
                answerWords(words.head)
                if let opened, exchange.answer.indices.contains(opened), let link = exchange.answer[opened].link {
                    AnswerLinkCard(link: link, bars: exchange.answer[opened].bars, text: text, act: acts ? act : nil) { turn(nil) }
                }
                if let tail = words.tail { answerWords(tail) }
                AnswerActionsRow(exchange: exchange, text: text, acts: acts, act: act)
            }
        }
        .padding(CGFloat.ds("s-3"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ds("surface-2"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
        // The conversation closed or the answer gone with its card open: the card's ring goes with it (E-links-3).
        .onDisappear { turn(nil) }
    }

    /// The answer's words, or the part before or after an open card, with its links tappable.
    private func answerWords(_ words: AttributedString) -> some View {
        Text(words)
            .dsType(.body)
            .foregroundStyle(Color.ds("ink"))
            .tint(Color.ds("accent"))
            .environment(\.openURL, OpenURLAction { url in
                guard let index = AnswerText.index(of: url), exchange.answer.indices.contains(index) else { return .discarded }
                turn(index)
                return .handled
            })
    }

    /// A link tapped (`tapped`) or its card closed (nil): its card opens, or closes when it was open; its ring in the notes
    /// follows (`AnswerText.turn`), the selection left as it is (Andrei's answer 3).
    private func turn(_ tapped: Int?) {
        let next = AnswerText.turn(exchange.answer, opened: opened, tapped: tapped)
        opened = next.opened
        if acts, let ring = next.ring { act(ring) }
    }
}

/// The consent before the first question (the web app's MentorPanel): exactly what each question sends, where it goes,
/// and what never goes; nothing is sent until the player agrees. Since v1.2 it lists the piece's counted facts too, and a
/// player who agreed to the list before is asked again (`AssistantController.consented`); a question in a draft has a list of
/// its own (`Wording.draft`, v1.2).
struct AssistantConsent: View {
    /// The words of one list: its title, its lead, each thing a question sends, and what never goes.
    struct Wording: Equatable {
        let title: String
        let lead: String
        let sent: [String]
        let not: String

        static let piece = Wording(
            title: "mentor.consentTitle", lead: "mentor.consentLead",
            sent: ["mentor.consentNotes", "mentor.consentDigest", "mentor.consentPiece", "mentor.consentQuestion"], not: "mentor.consentNot"
        )
        /// What a question in a draft's place sends (ADR 0034 section 6, the plan's answer 7; c-7b's words).
        static let draft = Wording(
            title: "mentor.draftConsentTitle", lead: "mentor.draftConsentLead",
            sent: ["mentor.draftConsentNotes", "mentor.draftConsentPlace", "mentor.draftConsentTechniques", "mentor.draftConsentQuestion"],
            not: "mentor.draftConsentNot"
        )
    }

    let text: UIText
    /// The player agreed to the list before it changed: the consent says why it asks again.
    var again = false
    var wording = Wording.piece
    let decide: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            Text(text[wording.title]).dsType(.heading)
            if again {
                Text(text["mentor.consentAgain"]).dsType(.body).fixedSize(horizontal: false, vertical: true)
            }
            Text(text[wording.lead]).dsType(.body)
            ForEach(wording.sent, id: \.self) { key in
                HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                    Text("•")
                    Text(text[key]).fixedSize(horizontal: false, vertical: true)
                }
                .dsType(.body)
            }
            Text(text["mentor.consentWhere"]).dsType(.body)
            Text(text[wording.not]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            HStack(spacing: CGFloat.ds("s-2")) {
                Button(text["mentor.agree"]) { decide(true) }
                    .buttonStyle(DSButtonStyle(kind: .primary))
                Button(text["mentor.notNow"]) { decide(false) }
                    .buttonStyle(DSButtonStyle(kind: .quiet))
            }
        }
        .foregroundStyle(Color.ds("ink"))
        .accessibilityElement(children: .contain)
    }
}

/// The piece's conversations kept on this iPad, newest first: each by its first question and when it was last asked. The
/// open one is tinted in a row's rounded rectangle (`DSItemStyle`'s `.rounded` outline, `r-s`), not a capsule (Andrei,
/// v0.8 finding 9).
struct AssistantChatList: View {
    @ObservedObject var assistant: AssistantController
    let text: UIText

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                if assistant.chats.isEmpty {
                    Text(text["padAssistant.noConversations"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                }
                ForEach(assistant.chats) { chat in
                    Button {
                        assistant.choose(chat.id)
                    } label: {
                        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                            Text(chat.title).dsType(.label).lineLimit(2).multilineTextAlignment(.leading)
                            Text(chat.updated.formatted(date: .abbreviated, time: .shortened))
                                .dsType(.caption).foregroundStyle(Color.ds("ink-3"))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(DSItemStyle(on: chat.id == assistant.currentId, outline: .rounded))
                    .accessibilityAddTraits(chat.id == assistant.currentId ? .isSelected : [])
                }
            }
            .padding(CGFloat.ds("s-3"))
        }
    }
}
