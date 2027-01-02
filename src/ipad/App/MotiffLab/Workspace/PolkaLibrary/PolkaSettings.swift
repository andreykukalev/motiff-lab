import SwiftUI

/// «Настройки» (brief 4.15, 6.8.8; canvas B-97, B-156): a sheet over the library, its parts in a column on the left and the
/// one chosen beside it, under its name and the close. In portrait and in a narrow window the column waits behind
/// «Разделы», as the library's does (P-05). What a part asks (the profile, the deleting) stands over the sheet.
struct PolkaSettings: View {
    @ObservedObject var library: LibraryModel
    let text: UIText
    let close: () -> Void

    /// The part shown; `PolkaSettings(section:)` is the one it opens on.
    @State private var section: PolkaSettingsSection
    @State private var sectionsOpen = false
    @State private var asking: PolkaAccountAsking?
    /// The screen wider than high, measured under the keyboard too, as the library's (`PolkaLibraryScreen.wideScreen`).
    @State private var wide = true

    init(section: PolkaSettingsSection, library: LibraryModel, text: UIText, close: @escaping () -> Void) {
        _section = State(initialValue: section)
        self.library = library
        self.text = text
        self.close = close
    }

    var body: some View {
        ZStack {
            PolkaDialogCard(width: PolkaMeasure.settingsWidth, close: close) {
                HStack(spacing: 0) {
                    if wide { sections }
                    page
                }
                .frame(maxHeight: PolkaMeasure.settingsHeight)
                .overlay(alignment: .leading) { if !wide && sectionsOpen { sectionsOver } }
            }
            // The sheet keeps its size under the keyboard of a dialog over it.
            .ignoresSafeArea(.keyboard)
            .accessibilityHidden(asking != nil)
            if let asking {
                PolkaAccountAskingDialog(asking: asking, library: library, text: text) { self.asking = nil }
            }
        }
        .background {
            Color.clear
                .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: { wide = $0 }
                .ignoresSafeArea()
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
        .background(PolkaColor.track)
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

    private var page: some View {
        PolkaSettingsPage(title: section.title(text), wide: wide, text: text, close: close) {
            if !wide {
                Button { sectionsOpen = true } label: {
                    Label { Text(text["polkaLibrary.sections"]) } icon: { PolkaIcon(.list, size: PolkaMeasure.iconMedium) }
                }
                .buttonStyle(.polka(.normal, place: .panel))
                .accessibilityIdentifier("ml-settings-sections-open")
            }
        } content: {
            switch section {
            case .account: PolkaAccountPage(library: library, text: text) { asking = $0 }
            case .appearance: PolkaAppearancePage(text: text)
            case .hand: PolkaWritingHandPage(text: text)
            case .notes: PolkaNoteNamesPage(text: text)
            case .reading: PolkaReadingPage(text: text)
            case .ai: PolkaAssistantPage(text: text)
            case .about: PolkaAboutPage(text: text)
            }
        }
    }
}

/// A page of the settings: its header, with what stands before its title (`leading`: «Разделы» in portrait) and the close,
/// and its content, scrolling.
struct PolkaSettingsPage<Leading: View, Content: View>: View {
    let title: String
    let wide: Bool
    let text: UIText
    let close: () -> Void
    @ViewBuilder let leading: Leading
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: PolkaSpace.md) {
                leading
                Text(title).polkaText(PolkaType.titlePanel).foregroundStyle(PolkaColor.ink).lineLimit(2)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                PolkaCloseButton(title: text["polkaLibrary.close"], close: close)
            }
            .padding(.leading, wide ? PolkaSpace.xxl : PolkaSpace.md)
            .padding(.trailing, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.panelHeader)
            .polkaCatches()
            .overlay(alignment: .bottom) { PolkaRule() }
            ScrollView {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, wide ? PolkaSpace.xxl : PolkaSpace.md)
                    .padding(.vertical, PolkaSpace.xl)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
