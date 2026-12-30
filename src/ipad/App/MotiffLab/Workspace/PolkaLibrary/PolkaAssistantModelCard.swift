import SwiftUI

/// Whose model answers, on the page «ИИ» of «Настройки» (ADR 0045 section 4, of 2026-12-26): the app's, or Claude on the
/// musician's own key, which is typed, seen by its end and deleted here. The rows stand on one white sheet (B-135), the field
/// is the form's (canvas AC-04).
struct PolkaAssistantModelCard: View {
    @ObservedObject var model: AssistantModelChoice
    let text: UIText
    /// Another model was chosen: another company, which has a consent of its own.
    let chosen: () -> Void
    @State private var typed = ""
    /// Why the key was not kept or not deleted, as the end of a UI text key.
    @State private var problem: String?
    @FocusState private var typing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            Text(text["padAssistant.model"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(AssistantModelSource.allCases, id: \.self) { source in
                    if source != AssistantModelSource.allCases.first { PolkaRule() }
                    PolkaChoiceRow(title: text["padAssistant.model.\(source.rawValue)"], detail: text["padAssistant.model.\(source.rawValue).line"],
                                   chosen: source == model.source, action: { choose(source) }, framed: false)
                        .accessibilityIdentifier("ml-settings-model-\(source.rawValue)")
                }
            }
            .polkaRaised(cornerRadius: PolkaRadius.lg)
            if model.source == .claude {
                if let end = model.standing.keyEnd { kept(end).polkaSettingsCell().polkaRaised(cornerRadius: PolkaRadius.lg) } else { field }
                if let problem { PolkaProblemLine(line: text["padAssistant.key.\(problem)"]) }
            }
        }
    }

    private func kept(_ end: String) -> some View {
        PolkaSettingsRow(title: text["padAssistant.key.kept"], detail: text.format("padAssistant.key.end", end)) {
            Button(text["padAssistant.key.delete"]) { problem = model.forgetKey() ? nil : "notDeleted" }
                .buttonStyle(.polka(.normal, place: .panel))
                .accessibilityIdentifier("ml-settings-key-delete")
        }
    }

    private var field: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaLabelledField(label: text["padAssistant.key"], focused: typing, refused: problem != nil, opensEmpty: true) {
                SecureField("", text: $typed)
                    .focused($typing)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(keep)
                    .accessibilityLabel(text["padAssistant.key"])
                    .accessibilityIdentifier("ml-settings-key")
            }
            Text(text["padAssistant.key.line"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            Button(text["padAssistant.key.save"], action: keep)
                .buttonStyle(.polka(.main, place: .panel))
                .disabled(typed.isEmpty)
                .accessibilityIdentifier("ml-settings-key-save")
        }
        .onChange(of: typed) { _, now in if !now.isEmpty { problem = nil } }
    }

    private func choose(_ source: AssistantModelSource) {
        (typed, problem, typing) = ("", nil, false)
        model.choose(source)
        chosen()
    }

    private func keep() {
        guard !typed.isEmpty else { return }
        problem = model.keep(key: typed)?.rawValue
        guard problem == nil else { return }
        (typed, typing) = ("", false)
        UIAccessibility.post(notification: .announcement, argument: text["padAssistant.key.kept"])
    }
}
