import SwiftUI

/// The parts of «Настройки», in the order of their list (canvas B-97). Only those that are done are here (kit rules,
/// «Ответы разработчику об ассистенте, 23.12»): the rest come at stage 10, each as a case with its name, its icon and
/// its page in `PolkaSettings`.
enum PolkaSettingsSection: CaseIterable {
    /// «Учётная запись и тариф».
    case account

    var icon: PolkaIconName {
        switch self {
        case .account: .user
        }
    }

    func title(_ text: UIText) -> String {
        switch self {
        case .account: text["polkaSettings.account"]
        }
    }
}

/// «Настройки» (brief 4.15, 6.8.8; canvas B-97, B-156): a sheet over the library, its parts in a column on the left and the
/// one chosen beside it, under its name and the close. In portrait and in a narrow window the column waits behind
/// «Разделы», as the library's does (P-05). What a part asks (the profile, the deleting) stands over the sheet.
struct PolkaSettings: View {
    @ObservedObject var library: LibraryModel
    let text: UIText
    let close: () -> Void

    @State private var section = PolkaSettingsSection.account
    @State private var sectionsOpen = false
    @State private var asking: PolkaAccountAsking?

    var body: some View {
        ZStack {
            GeometryReader { proxy in
                let wide = proxy.size.width > proxy.size.height
                PolkaDialogCard(width: PolkaMeasure.settingsWidth, close: close) {
                    HStack(spacing: 0) {
                        if wide { sections }
                        page(wide: wide)
                    }
                    .frame(maxHeight: PolkaMeasure.settingsHeight)
                    .overlay(alignment: .leading) { if !wide && sectionsOpen { sectionsOver } }
                }
            }
            // The sheet keeps its shape and its size under the keyboard of a dialog over it.
            .ignoresSafeArea(.keyboard)
            .accessibilityHidden(asking != nil)
            if let asking {
                PolkaAccountAskingDialog(asking: asking, library: library, text: text) { self.asking = nil }
            }
        }
    }

    private var sections: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                Text(text["polkaLibrary.settings"]).polkaText(PolkaType.display).foregroundStyle(PolkaColor.ink)
                    .padding(.horizontal, PolkaSpace.sm)
                    .padding(.bottom, PolkaSpace.sm)
                    .accessibilityAddTraits(.isHeader)
                ForEach(PolkaSettingsSection.allCases, id: \.self) { one in
                    PolkaSectionRow(icon: one.icon, title: one.title(text), chosen: one == section) {
                        section = one
                        sectionsOpen = false
                    }
                }
            }
            .padding(PolkaSpace.md)
        }
        .frame(width: PolkaMeasure.settingsSections)
        .background(PolkaColor.surface2)
        .overlay(alignment: .trailing) { PolkaColor.line.frame(width: PolkaSize.lineWidth) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaLibrary.sections"])
    }

    /// The column over the page, opened by «Разделы»; a part chosen or a touch beside it closes it.
    private var sectionsOver: some View {
        ZStack(alignment: .leading) {
            PolkaColor.scrim.onTapGesture { sectionsOpen = false }.accessibilityHidden(true)
            sections
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape) { sectionsOpen = false }
        }
    }

    private func page(wide: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: PolkaSpace.md) {
                if !wide {
                    Button { sectionsOpen = true } label: {
                        Label { Text(text["polkaLibrary.sections"]) } icon: { PolkaIcon(.list, size: PolkaMeasure.iconMedium) }
                    }
                    .buttonStyle(.polka(.normal, place: .panel))
                }
                Text(section.title(text)).polkaText(PolkaType.titlePanel).foregroundStyle(PolkaColor.ink).lineLimit(2)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                PolkaCloseButton(title: text["polkaLibrary.close"], close: close)
            }
            .padding(.leading, wide ? PolkaSpace.xxl : PolkaSpace.md)
            .padding(.trailing, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.panelHeader)
            .overlay(alignment: .bottom) { PolkaRule() }
            ScrollView {
                Group {
                    switch section {
                    case .account: PolkaAccountPage(library: library, text: text) { asking = $0 }
                    }
                }
                .padding(.horizontal, wide ? PolkaSpace.xxl : PolkaSpace.md)
                .padding(.vertical, PolkaSpace.xl)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
