import SwiftUI

/// The card of «Запомни это» under an answer (canvas B-24h): the musician's words in a field they can correct, «Записать»
/// and «Не надо». Written or left, one line says so, and «Вернуть как было» brings the card back.
struct PolkaAssistantObservationCard: View {
    let offer: AssistantObservationOffer
    @ObservedObject var cards: AssistantObservationCards
    let text: UIText

    var body: some View {
        PolkaAssistantCard {
            if offer.state == .offered {
                PolkaAssistantObservationForm(offer: offer, cards: cards, text: text)
            } else {
                VStack(alignment: .leading, spacing: PolkaSpace.md) {
                    PolkaAssistantLine(words: text[said])
                    if let failure = cards.failures[offer.id] { PolkaProblemLine(line: text[failure.problem.words]).id(failure.id) }
                    VStack(spacing: 0) {
                        PolkaRule()
                        PolkaAssistantActionButton(title: text["polkaPiece.assistant.back"], icon: .undo) {
                            Task { await cards.takeBack(offer.id) }
                        }
                        .disabled(cards.busy.contains(offer.id))
                        .accessibilityIdentifier("ml-assistant-remember-back")
                    }
                }
            }
        }
        .onChange(of: offer.state) { _, _ in UIAccessibility.post(notification: .announcement, argument: text[said]) }
    }

    /// How the card stands, in the words it shows first.
    private var said: String {
        switch offer.state {
        case .offered: "polkaPiece.assistant.remember"
        case .written: "polkaPiece.assistant.remember.written"
        case .declined: "polkaPiece.assistant.remember.declined"
        }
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
            Text(text["polkaPiece.assistant.remember"]).polkaText(PolkaType.cardTitle).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            field
            PolkaAssistantLine(words: text["polkaPiece.assistant.remember.line"], style: PolkaType.caption, colour: PolkaColor.textMuted)
            if let failure = cards.failures[offer.id] { PolkaProblemLine(line: text[failure.problem.words]).id(failure.id) }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.sm) { buttons }
                VStack(spacing: PolkaSpace.sm) { buttons }
            }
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

    @ViewBuilder private var buttons: some View {
        button("polkaPiece.assistant.remember.no", .x) { cards.decline(words, on: offer.id) }
            .buttonStyle(.polka(.normal))
            .accessibilityIdentifier("ml-assistant-remember-no")
        button("polkaLibrary.observations.write", .check) { Task { await cards.write(words, on: offer.id) } }
            .buttonStyle(.polka(.main))
            .disabled(!OwnObservation.writes(words))
            .accessibilityLabel(text["polkaLibrary.observations.write.spoken"])
            .accessibilityIdentifier("ml-assistant-remember-write")
    }

    private func button(_ title: String, _ icon: PolkaIconName, action: @escaping () -> Void) -> some View {
        Button {
            focused = false
            action()
        } label: {
            Label { Text(text[title]).lineLimit(1) } icon: { PolkaIcon(icon, size: PolkaMeasure.iconMedium) }
                .frame(maxWidth: .infinity)
        }
    }
}
