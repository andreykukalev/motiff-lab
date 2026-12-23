import SwiftUI

/// The parts of «Настройки», in the order of their list (canvas B-97). Only those that are done are here (kit rules,
/// «Ответы разработчику об ассистенте, 23.12»): the rest come at stage 10, each as a case with its name, its icon and
/// its page in `PolkaSettings`.
enum PolkaSettingsSection: CaseIterable {
    /// «Учётная запись и тариф», «ИИ».
    case account, ai

    var icon: PolkaIconName {
        switch self {
        case .account: .user
        case .ai: .spark
        }
    }

    func title(_ text: UIText) -> String {
        switch self {
        case .account: text["polkaSettings.account"]
        case .ai: text["polkaSettings.ai"]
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

    /// It was opened to sign in, on the form: once that is over the sheet goes too, back to what asked for it.
    let signingIn: Bool
    /// The part shown; `PolkaSettings(section:)` is the one it opens on.
    @State private var section: PolkaSettingsSection
    @State private var sectionsOpen = false
    @State private var asking: PolkaAccountAsking?
    /// The forms of signing in while they are open, in the page's place.
    @State private var forms: SignInController?
    /// The screen wider than high, measured under the keyboard too, as the library's (`PolkaLibraryScreen.wideScreen`).
    @State private var wide = true
    @EnvironmentObject private var account: Account

    init(section: PolkaSettingsSection, signingIn: Bool = false, library: LibraryModel, text: UIText, close: @escaping () -> Void) {
        _section = State(initialValue: section)
        self.signingIn = signingIn
        self.library = library
        self.text = text
        self.close = close
    }

    var body: some View {
        ZStack {
            PolkaDialogCard(width: PolkaMeasure.settingsWidth, close: closeOutside) {
                HStack(spacing: 0) {
                    if wide { sections }
                    if let forms {
                        PolkaSignInPage(forms: forms, wide: wide, text: text, close: close) {
                            self.forms = nil
                            if signingIn, section == .account { close() }
                        }
                    } else {
                        page
                    }
                }
                .frame(maxHeight: PolkaMeasure.settingsHeight)
                .overlay(alignment: .leading) { if !wide && sectionsOpen { sectionsOver } }
            }
            // The sheet keeps its size under the keyboard of a dialog over it; its own forms scroll in the room left.
            .ignoresSafeArea(forms == nil ? .keyboard : [])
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
        .onAppear { if signingIn { signIn() } }
        .onDisappear { forms?.close() }
    }

    /// «Войти», with the email of a sign-in that expired.
    private func signIn() {
        let forms = SignInController(service: NativeSignIn(account: account))
        forms.mail = account.email ?? ""
        forms.open(.signIn)
        self.forms = forms
    }

    /// A touch outside closes the sheet, but not over a form being typed (E-account-7).
    private func closeOutside() {
        if forms == nil { close() }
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
                        forms?.close()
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
            case .account: PolkaAccountPage(library: library, text: text, signIn: signIn) { asking = $0 }
            case .ai: PolkaAssistantPage(text: text)
            }
        }
    }
}

/// A page of the settings: its header, with what stands before its title (`leading`: «Разделы» in portrait, «Назад» on a
/// page inside a part) and the close, and its content, scrolling.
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
