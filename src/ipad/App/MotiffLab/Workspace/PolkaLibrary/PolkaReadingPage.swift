import SwiftUI

/// «Чтение нот» of «Настройки» (canvas B-96; brief 4.15.5): whether the page follows the playing, and what of the musician's own
/// work shows in the notes of every piece. Of the board's rows only those the app reads are here: the lines and the bars are each
/// piece's own («Ещё»), and the notes have no signs of other versions' differences and of marked facts.
struct PolkaReadingPage: View {
    let text: UIText
    @ObservedObject private var settings = DeviceSettings.shared

    /// What one switch shows: music-core's settings it stands for, all at once.
    enum Shown: String, CaseIterable {
        case phrases, marks, fingering

        var ids: [String] {
            switch self {
            case .phrases: ["layers.phrases"]
            case .marks: MarksModel.written.map { "layers.\($0)" }
            case .fingering: ["layers.fingering"]
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            toggle("follow", detail: text["polkaSettings.reading.follow.detail"], ids: ["playback.follow"]).polkaRaised()
            Text(text["polkaSettings.reading.shown"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, PolkaSpace.sm)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Shown.allCases, id: \.self) { one in
                    if one != Shown.allCases.first { PolkaRule() }
                    toggle(one.rawValue, detail: one == .marks ? text["polkaSettings.reading.marks.detail"] : nil, ids: one.ids)
                }
            }
            .polkaRaised()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-settings-reading")
    }

    private func toggle(_ name: String, detail: String?, ids: [String]) -> some View {
        PolkaToggle(title: text["polkaSettings.reading.\(name)"], detail: detail,
                    isOn: Binding(get: { ids.allSatisfy(settings.isOn) }, set: { on in settings.set(ids, on ? "on" : "off") }))
            .accessibilityIdentifier("ml-settings-reading-\(name)")
            .polkaSettingsCell()
    }
}
