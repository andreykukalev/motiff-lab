import SwiftUI

/// The question's field at the foot of the assistant's panel (canvas B-24, B-04): typed or dictated, its microphone and
/// «Отправить вопрос» at its end. The question is `AssistantQuestion`'s, so it stays while the panel is closed, the iPad
/// turned or something stands between it and its answer; it goes only by the button or ⌘↩. While its answer is on the
/// way the field cannot be changed; with no network and nothing written it says so (B-15).
struct PolkaAssistantFoot: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var desk: AssistantDesk
    @ObservedObject var conversations: AssistantConversations
    @ObservedObject var question: AssistantQuestion
    let send: () -> Void
    @StateObject private var dictation: Dictation
    @FocusState private var focused: Bool
    @Environment(\.scenePhase) private var phase
    @Environment(\.polkaPanelsAway) private var away

    init(session: PolkaPieceSession, selection: SelectionModel, desk: AssistantDesk, conversations: AssistantConversations,
         send: @escaping () -> Void) {
        self.session = session
        self.selection = selection
        self.desk = desk
        self.conversations = conversations
        question = desk.question
        self.send = send
        _dictation = StateObject(wrappedValue: Dictation(language: session.text.language))
    }

    private var text: UIText { session.text }
    private var waiting: Bool { desk.asked != nil }
    /// No network, and nothing written that waits for it.
    private var offline: Bool { desk.standing == RelayProblem.offline.note && question.text.isEmpty }

    private var prompt: String {
        offline ? text["polkaPiece.assistant.field.offline"] : PolkaPieceAssistant(session).prompt(more: conversations.current != nil)
    }

    var body: some View {
        PolkaAssistantFootGround {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                field
                if question.tooLong { PolkaProblemLine(line: text["polkaPiece.assistant.tooLong"]) }
                PolkaDictationLine(dictation: dictation, text: text)
            }
        }
        .onAppear { dictation.write = { [question] in question.text = $0 } }
        .onDisappear { dictation.halt() }
        .onChange(of: phase) { _, now in if now == .background { dictation.halt() } }
        .onChange(of: away) { _, now in if now { dictation.halt() } }
        // Typed in while it hears: the words stay as typed, not written over by the next ones heard.
        .onChange(of: question.text) { _, now in if now != dictation.flow.text { dictation.halt() } }
    }

    private var field: some View {
        HStack(alignment: .bottom, spacing: 0) {
            TextField(prompt, text: $question.text, axis: .vertical)
                .polkaText(PolkaType.body).foregroundStyle(waiting ? PolkaColor.textMuted : PolkaColor.ink)
                .lineLimit(1...4)
                .focused($focused)
                .padding(.vertical, PolkaSpace.lg)
                .accessibilityLabel(prompt)
                .accessibilityIdentifier("ml-assistant-field")
            Group {
                PolkaDictateButton(dictation: dictation, name: text["polkaPiece.assistant.dictate"], text: text) { question.text }
                    .accessibilityIdentifier("ml-assistant-dictate")
                sendButton
            }
            .padding(.vertical, PolkaSpace.xs)
        }
        .disabled(waiting || offline)
        .padding(.leading, PolkaSpace.lg)
        .padding(.trailing, PolkaSpace.xs)
        .polkaField(focused: focused, height: PolkaMeasure.assistantField, radius: PolkaRadius.lg)
    }

    private var sendButton: some View {
        let name = text["polkaPiece.assistant.send"]
        return Button {
            dictation.halt()
            focused = false
            send()
        } label: {
            PolkaIcon(.up, size: PolkaMeasure.iconMedium)
        }
        .buttonStyle(PolkaAssistantSendStyle())
        .keyboardShortcut(.return, modifiers: .command)
        // Unseen, behind the notes or with the panels away, the keys send nothing.
        .disabled(!question.mayGo || away)
        .accessibilityLabel(name)
        .accessibilityHint(waiting ? text["polkaPiece.assistant.send.busy"] : "")
        .help(name)
        .accessibilityIdentifier("ml-assistant-send")
    }
}

/// «Отправить вопрос»: an `ink` disc of 40 in a touch target of 44, a `hair` ring while there is nothing to send.
private struct PolkaAssistantSendStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            configuration.label
                .foregroundStyle(state.enabled ? PolkaColor.paper : PolkaColor.nodata)
                .frame(width: PolkaMeasure.assistantSend, height: PolkaMeasure.assistantSend)
                .background(!state.enabled ? PolkaColor.paper : state.pressed ? PolkaColor.statePrimaryPressed : PolkaColor.ink, in: Circle())
                .overlay { if !state.enabled { Circle().strokeBorder(PolkaColor.hair, lineWidth: PolkaMeasure.controlBorderWidth) } }
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                .contentShape(Circle())
                .polkaFocusRing(state.focused, cornerRadius: PolkaSize.touchMin / 2)
        }
    }
}
