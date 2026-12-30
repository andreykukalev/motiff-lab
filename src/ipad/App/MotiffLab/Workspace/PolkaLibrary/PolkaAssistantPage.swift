import SwiftUI

/// «ИИ» of «Настройки» (brief 4.14.6, 4.15.9; canvas B-98, B-160): whose model answers (`PolkaAssistantModelCard`), how
/// the assistant's consent stands with the one button that gives or withdraws it, and what the assistant gets and never
/// gets, seen before the consent is given. The conversations are not touched by any of them.
struct PolkaAssistantPage: View {
    @EnvironmentObject private var consent: AssistantConsent
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.lg) {
            PolkaAssistantModelCard(model: consent.model, text: text) { Task { await consent.refresh() } }
            // Nothing is said of the consent until music-core's list is read, which takes a moment.
            if let list = consent.list, let status = consent.status {
                PolkaCard { standing(status) }
                ViewThatFits(in: .horizontal) { // E-settings-ai-1
                    HStack(alignment: .top, spacing: PolkaSpace.md) { cards(list, status) }
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: PolkaSpace.md) { cards(list, status) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task { await consent.refresh() }
        .onChange(of: consent.status) { before, now in
            // The button changes under the finger: VoiceOver is told what it did.
            if before != nil, let now { UIAccessibility.post(notification: .announcement, argument: now.title(text)) }
        }
    }

    private func standing(_ status: AssistantConsentStatus) -> some View {
        PolkaSettingsRow(title: status.title(text), detail: status.line(text)) {
            Button(status.action(text)) {
                if status.isGiven { consent.withdraw() } else { Task { await consent.agree() } }
            }
            .buttonStyle(.polka(status.isGiven ? .normal : .main, place: .panel))
            .accessibilityIdentifier("ml-settings-consent")
        }
    }

    @ViewBuilder private func cards(_ list: AssistantConsentList, _ status: AssistantConsentStatus) -> some View {
        card {
            AssistantConsentAsked(list: list, heading: status.heading(text), text: text)
            AssistantConsentAsBefore(list: list, text: text)
            AssistantConsentNote(words: list.goes(text))
        }
        card { AssistantConsentNever(text: text) }
    }

    /// Only read, so on the window's plate; beside each other the two are as high as the higher one.
    private func card(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md, content: content)
            .frame(maxHeight: .infinity, alignment: .top)
            .polkaPlate()
            .frame(idealWidth: PolkaMeasure.settingsCardLeast, maxWidth: .infinity)
    }
}
