import SwiftUI

/// «Названия нот» of «Настройки» (canvas B-135): how the app names notes, and whether the falling notes have their names on.
struct PolkaNoteNamesPage: View {
    let text: UIText
    @ObservedObject private var settings = DeviceSettings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            naming.polkaSettingsCell()
            PolkaRule()
            PolkaToggle(title: text["polkaSettings.notes.lanes"], detail: text["polkaSettings.notes.lanes.detail"],
                        isOn: Binding(get: { settings[PolkaLanesModel.namesSetting] != "off" },
                                      set: { settings.set(PolkaLanesModel.namesSetting, $0 ? "on" : "off") }))
                .accessibilityIdentifier("ml-settings-lane-names")
                .polkaSettingsCell()
        }
        .polkaRaised(cornerRadius: PolkaRadius.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("ml-settings-notes")
    }

    /// The segments beside their name, or under it where the page is narrow or the text large.
    private var naming: some View {
        let words = PolkaTitleAndDetail(title: text["polkaSettings.notes.naming"], detail: text["polkaSettings.notes.naming.detail"])
            .fixedSize(horizontal: false, vertical: true)
        let segments = PolkaNamingSegments(name: text["polkaSettings.notes.naming"], text: text)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.md) {
                words.frame(idealWidth: PolkaMeasure.settingsCardLeast, maxWidth: .infinity, alignment: .leading)
                segments.fixedSize()
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                words
                segments
            }
        }
    }
}
