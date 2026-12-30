import SwiftUI

/// The foot of the assistant's panel (instruction of 29 December, part 5; canvas B-04, B-24, B-24d, B-24l): the question's field,
/// typed or dictated, with its microphone and «Отправить вопрос» or, while an answer is written, «Остановить»; over it one line
/// at most. It is there in every state and its lower edge never moves: a long question grows it upwards, to five lines, and
/// then scrolls inside. The question is `AssistantQuestion`'s, so it stays while the panel is closed, the iPad turned or
/// something stands between it and its answer; it goes only by the button or ⌘↩.
struct PolkaAssistantFoot: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var desk: AssistantDesk
    @ObservedObject var conversations: AssistantConversations
    @ObservedObject var ready: AssistantReadyQuestions
    @ObservedObject var question: AssistantQuestion
    /// The list of conversations shows in the middle.
    let listing: Bool
    /// The ready questions show in the conversation's place.
    @Binding var choosing: Bool
    /// «Проверить».
    let check: () -> Void
    /// «Подробнее» about Pro.
    let whatPro: () -> Void
    let send: () -> Void
    @StateObject private var dictation: Dictation
    @FocusState private var focused: Bool
    @Environment(\.scenePhase) private var phase
    @Environment(\.isEnabled) private var enabled
    @Environment(\.polkaPanelsAway) private var away

    init(session: PolkaPieceSession, selection: SelectionModel, desk: AssistantDesk, conversations: AssistantConversations,
         ready: AssistantReadyQuestions, listing: Bool, choosing: Binding<Bool>, check: @escaping () -> Void,
         whatPro: @escaping () -> Void, send: @escaping () -> Void) {
        self.session = session
        self.selection = selection
        self.desk = desk
        self.conversations = conversations
        self.ready = ready
        question = desk.question
        self.listing = listing
        _choosing = choosing
        self.check = check
        self.whatPro = whatPro
        self.send = send
        _dictation = StateObject(wrappedValue: Dictation(language: session.text.language))
    }

    private var text: UIText { session.text }
    /// The answer shown is still being written.
    private var writing: Bool { desk.askedHere != nil }
    private var begun: Bool { conversations.current != nil || writing }

    private var line: PolkaAssistantFootLine? {
        PolkaAssistantFootLine.of(standing: desk.standing, hasPro: desk.hasPro, listing: listing, begun: begun, choosing: choosing,
                                  offers: !ready.listed.isEmpty)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            above
            field
        }
        .padding(.horizontal, PolkaSpace.lg)
        .padding(.top, PolkaSpace.xs)
        .padding(.bottom, PolkaAssistantMeasure.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PolkaColor.paper)
        .overlay(alignment: .top) { PolkaAssistantRule() }
        .polkaAboveKeyboard()
        .onAppear {
            dictation.write = { [question] in question.text = $0 }
            // One microphone: a take being recorded is kept as a question is dictated.
            dictation.begins = { [takes = session.tools.takes] in takes.leave() }
        }
        .onDisappear { dictation.halt() }
        .onChange(of: enabled) { _, on in if !on { dictation.halt() } }
        .onChange(of: phase) { _, now in if now == .background { dictation.halt() } }
        .onChange(of: away) { _, now in if now { dictation.halt() } }
        // Typed in while it hears: the words stay as typed, not written over by the next ones heard.
        .onChange(of: question.text) { _, now in if now != dictation.flow.text { dictation.halt() } }
    }

    /// What stands over the field, the first of: the consent's two buttons (B-24d), what is wrong with the question, what the
    /// microphone says, the line. Under the field nothing stands, so nothing moves it.
    @ViewBuilder private var above: some View {
        if !listing, desk.standing.map(AssistantRecovery.of) == .consent {
            AssistantConsentButtons(text: text, agree: { Task { await desk.agree() } }, notNow: desk.notNow)
                .padding(.vertical, PolkaSpace.sm)
        } else if question.tooLong {
            PolkaProblemLine(line: text["polkaPiece.assistant.tooLong"]).padding(.vertical, PolkaSpace.sm)
        } else if PolkaDictationLine.speaks(dictation.flow) {
            PolkaDictationLine(dictation: dictation, text: text).padding(.vertical, PolkaSpace.sm)
        } else if let line {
            PolkaAssistantFootLineView(line: line, text: text, checking: line == .offline && desk.checking) { press(line) }
        } else {
            Color.clear.frame(height: PolkaSpace.sm)
        }
    }

    private func press(_ line: PolkaAssistantFootLine) {
        switch line {
        case .offline: check()
        case .pro: whatPro()
        case .ready: choosing = true
        case .conversation: choosing = false
        }
    }

    private var field: some View {
        let prompt = PolkaPieceAssistant(session).prompt(more: begun)
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        return HStack(alignment: .bottom, spacing: 0) {
            TextField(prompt, text: $question.text, axis: .vertical)
                .polkaText(PolkaType.body.sized(PolkaAssistantMeasure.fieldText)).foregroundStyle(PolkaColor.ink)
                .lineLimit(1...PolkaAssistantMeasure.fieldLines)
                .focused($focused)
                .padding(.vertical, PolkaAssistantMeasure.inset)
                .polkaListTouch(nil)
                .accessibilityLabel(prompt)
                .accessibilityIdentifier("ml-assistant-field")
            Group {
                PolkaDictateButton(dictation: dictation, name: text["polkaPiece.assistant.dictate"], text: text) { question.text }
                    .accessibilityIdentifier("ml-assistant-dictate")
                if writing { stopButton } else { sendButton }
            }
            .padding(.vertical, PolkaSpace.xs)
        }
        .padding(.leading, PolkaSpace.lg)
        .padding(.trailing, PolkaSpace.xs)
        .frame(minHeight: PolkaAssistantMeasure.field)
        .background(PolkaColor.raised, in: shape)
        .overlay {
            shape.strokeBorder(focused ? PolkaColor.ink : PolkaColor.controlBorder, lineWidth: PolkaAssistantMeasure.fieldLine)
                .allowsHitTesting(false)
        }
        .contentShape(shape)
    }

    private var sendButton: some View {
        let name = text["polkaPiece.assistant.send"]
        return Button {
            dictation.halt()
            focused = false
            send()
        } label: {
            PolkaIcon(.send, size: PolkaMeasure.iconMedium)
        }
        .buttonStyle(PolkaAssistantSendStyle())
        .keyboardShortcut(.return, modifiers: .command)
        // Unseen, behind the notes or with the panels away, the keys send nothing; and one question goes at a time.
        .disabled(!question.mayGo || away || desk.asked != nil)
        .accessibilityLabel(name)
        .accessibilityHint(desk.asked == nil ? "" : text["polkaPiece.assistant.send.busy"])
        .help(name)
        .accessibilityIdentifier("ml-assistant-send")
    }

    private var stopButton: some View {
        let name = text["polkaPiece.assistant.stop"]
        return Button {
            desk.stop()
            UIAccessibility.post(notification: .announcement, argument: text["polkaPiece.assistant.stopped"])
        } label: {
            PolkaIcon(.stop, size: PolkaMeasure.iconMedium)
        }
        .buttonStyle(PolkaAssistantSendStyle())
        .accessibilityLabel(name)
        .help(name)
        .accessibilityIdentifier("ml-assistant-stop")
    }
}

/// «Отправить вопрос» and «Остановить ответ»: an `ink` disc of 36 in its 44 to touch, pale while there is nothing to send.
private struct PolkaAssistantSendStyle: PolkaPressable {
    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        label
            .foregroundStyle(state.enabled ? PolkaColor.paper : PolkaColor.textMuted)
            .frame(width: PolkaAssistantMeasure.send, height: PolkaAssistantMeasure.send)
            .background(!state.enabled ? PolkaAssistantMeasure.sendOff : state.pressed ? PolkaColor.statePrimaryPressed : PolkaColor.ink, in: Circle())
            .polkaFocusRing(state.focused, cornerRadius: PolkaAssistantMeasure.send / 2)
            .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
            .contentShape(Rectangle())
    }
}
