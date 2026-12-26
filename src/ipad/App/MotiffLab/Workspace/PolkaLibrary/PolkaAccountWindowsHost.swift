import SwiftUI

/// Lays the account's windows over the screens (PolkaLibraryRoot). What is under a window is out of VoiceOver's reach, as
/// under the intake's dialogs (PolkaIntakeHost).
struct PolkaAccountWindowsHost: ViewModifier {
    @ObservedObject var windows: PolkaAccountWindows
    let library: LibraryModel

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(windows.isOpen)
            .overlay { over }
    }

    private var over: some View {
        let text = UIText.of(library.language)
        return ZStack {
            if let section = windows.settings {
                PolkaSettings(section: section, library: library, text: text, close: windows.closeSettings)
                    .accessibilityHidden(windows.window != nil)
            }
            switch windows.window {
            case .signIn(let forms): PolkaSignInWindow(forms: forms, text: text, close: windows.closeWindow)
            case .account: PolkaAccountWindow(library: library, text: text)
            case nil: EmptyView()
            }
        }
    }
}
