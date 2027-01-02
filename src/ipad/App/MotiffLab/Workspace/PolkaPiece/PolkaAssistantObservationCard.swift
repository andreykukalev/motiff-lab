import SwiftUI

/// The card of «Запомни это» under an answer (canvas B-24h): the musician's words in a field they can correct, «Записать»
/// and «Не надо». Written, it stands as what the app did by words
/// (B-24e): a line, and «Вернуть как было», which brings the card back. Left with «Не надо», it is not shown.
struct PolkaAssistantObservationCard: View {
    let offer: AssistantObservationOffer
    @ObservedObject var cards: AssistantObservationCards
    let text: UIText

    var body: some View {
        PolkaAssistantCard {
            if isWritten { written } else { PolkaAssistantObservationForm(offer: offer, cards: cards, text: text) }
        }
        .onChange(of: offer.state) { _, _ in UIAccessibility.post(notification: .announcement, argument: text[said]) }
    }

    private var written: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            PolkaAssistantLine(words: text[said])
            if let failure = cards.failures[offer.id] { PolkaProblemLine(line: text[failure.problem.words]).id(failure.id) }
            VStack(spacing: 0) {
                PolkaRule()
                PolkaAssistantActionButton(title: text["polkaPiece.assistant.back"], icon: .loop) {
                    Task { await cards.takeBack(offer.id) }
                }
                .disabled(cards.busy.contains(offer.id))
                .accessibilityIdentifier("ml-assistant-remember-back")
            }
        }
    }

    private var isWritten: Bool {
        if case .written = offer.state { true } else { false }
    }

    /// How the card stands, in the words it shows first.
    private var said: String {
        isWritten ? "polkaPiece.assistant.remember.written" : "polkaPiece.assistant.remember"
    }
}

private extension AssistantObservationCards.Problem {
    /// The UI text key that says it.
    var words: String {
        switch self {
        case .notWritten: "polkaLibrary.observations.notSaved"
        case .changedSince: "polkaPiece.assistant.remember.changed"
        case .notTakenBack: "polkaPiece.assistant.remember.notTakenBack"
        }
    }
}

/// The words still to be written or not. What is corrected stays with the card when the panel closes, unwritten.
private struct PolkaAssistantObservationForm: View {
    let offer: AssistantObservationOffer
    @ObservedObject var cards: AssistantObservationCards
    let text: UIText
    @State private var words: String
    @FocusState private var focused: Bool
    @Environment(\.scenePhase) private var phase

    init(offer: AssistantObservationOffer, cards: AssistantObservationCards, text: UIText) {
        self.offer = offer
        self.cards = cards
        self.text = text
        _words = State(initialValue: offer.text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            Text(text["polkaPiece.assistant.remember"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            field
            PolkaAssistantLine(words: text["polkaPiece.assistant.remember.line"], style: PolkaType.caption, colour: PolkaColor.textMuted)
            if let failure = cards.failures[offer.id] { PolkaProblemLine(line: text[failure.problem.words]).id(failure.id) }
            PolkaDecisionButtons(refuse: action("polkaPiece.assistant.remember.no") {
                                     cards.decline(words, on: offer.id)
                                     UIAccessibility.post(notification: .announcement, argument: text["polkaPiece.assistant.remember.declined"])
                                 },
                                 accept: action("polkaLibrary.observations.write") { Task { await cards.write(words, on: offer.id) } },
                                 acceptSpoken: text["polkaLibrary.observations.write.spoken"], waits: !OwnObservation.writes(words),
                                 id: "ml-assistant-remember")
        }
        .disabled(cards.busy.contains(offer.id))
        .onDisappear { cards.keep(words, on: offer.id) }
        .onChange(of: phase) { _, now in if now == .background { cards.keep(words, on: offer.id) } }
    }

    private var field: some View {
        TextField(text["polkaLibrary.observations.field"], text: $words, axis: .vertical)
            .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
            .focused($focused)
            .padding(PolkaSpace.md)
            .polkaField(focused: focused)
            .accessibilityLabel(text["polkaLibrary.observations.field"])
            .accessibilityIdentifier("ml-assistant-remember-field")
    }

    /// A button's action, the field left first.
    private func action(_ title: String, _ done: @escaping () -> Void) -> PolkaAction {
        PolkaAction(title: text[title]) {
            focused = false
            done()
        }
    }
}
