import SwiftUI

/// «Названия нот» of «Настройки» (canvas B-135): how the app names notes, and whether the falling notes have their names on.
struct PolkaNoteNamesPage: View {
    let text: UIText
    @ObservedObject private var settings = DeviceSettings.shared

    var body: some View {
        PolkaCard {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaTitleAndDetail(title: text["polkaSettings.notes.naming"], detail: text["polkaSettings.notes.naming.detail"])
                    .fixedSize(horizontal: false, vertical: true)
                PolkaNamingSegments(name: text["polkaSettings.notes.naming"], text: text)
                PolkaRule(colour: PolkaColor.hair)
                PolkaToggle(title: text["polkaSettings.notes.lanes"], detail: text["polkaSettings.notes.lanes.detail"],
                            isOn: Binding(get: { settings[PolkaLanesModel.namesSetting] != "off" },
                                          set: { settings.set(PolkaLanesModel.namesSetting, $0 ? "on" : "off") }))
                    .accessibilityIdentifier("ml-settings-lane-names")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("ml-settings-notes")
    }
}
