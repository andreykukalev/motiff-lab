import SwiftUI

/// «Рука» of «Настройки» (canvas B-134; Andrei, 2026-12-30): which hand writes, told by the stylus unless the musician says, and how
/// large the hand is that the fingering hints are for.
struct PolkaWritingHandPage: View {
    let text: UIText
    @AppStorage(WritingHand.key) private var writes = WritingHand.byLean.rawValue
    @AppStorage(HandSize.key) private var size = HandSize.medium.rawValue

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xl) {
            choices("writes", WritingHand.allCases.map(\.rawValue), chosen: writes) { WritingHand(rawValue: $0)?.choose() }
            // What is kept and is no size reads as «Средняя» (`HandSize.saved`), here too.
            choices("size", detail: text["polkaSettings.hand.size.detail"], HandSize.allCases.map(\.rawValue),
                    chosen: (HandSize(rawValue: size) ?? .medium).rawValue) { HandSize(rawValue: $0)?.keep() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("ml-settings-hand")
    }

    /// One setting: its name over a card of its choices.
    private func choices(_ setting: String, detail: String? = nil, _ all: [String], chosen: String, choose: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaTitleAndDetail(title: text["polkaSettings.hand.\(setting)"], detail: detail)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(all, id: \.self) { one in
                    if one != all.first { PolkaRule() }
                    PolkaChoiceRow(title: text["polkaSettings.hand.\(one)"], detail: text["polkaSettings.hand.\(one).detail"],
                                   chosen: chosen == one, action: { choose(one) }, framed: false)
                        .accessibilityIdentifier("ml-settings-hand-\(one)")
                }
            }
            .polkaRaised(cornerRadius: PolkaRadius.lg)
        }
    }
}
