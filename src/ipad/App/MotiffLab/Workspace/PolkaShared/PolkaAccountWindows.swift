import SwiftUI

/// What stands over the whole app about the account (brief 4.1.20; kit rules, «Вход и учётная запись»): the small window of
/// signing in or of who is signed in, and «Настройки» under it. The one owner of both, whoever opens them: «Ещё» of the
/// notes and of a PDF, the library's column, the assistant, the settings themselves. The screen under them stays as it
/// was, so the player is where they were once a window closes.
@MainActor
final class PolkaAccountWindows: ObservableObject {
    enum Window {
        /// AC-04, AC-05, AC-15: the forms, open on one of them.
        case signIn(SignInController)
        /// AC-06.
        case account
    }

    /// Who has just signed in, by the name to tell («Вы вошли: Ирина Смирнова», AC-07); a new one each time.
    struct Welcome: Equatable {
        let name: String
        let id = UUID()

        /// The line told where the player is, on the library as on a piece.
        @MainActor func words(_ text: UIText) -> String {
            name.isEmpty ? text["polkaAccount.welcome.noName"] : text.format("polkaAccount.welcome", name)
        }
    }

    @Published private(set) var window: Window?
    /// The part «Настройки» were opened on; nil while they are closed.
    @Published private(set) var settings: PolkaSettingsSection?
    @Published private(set) var welcome: Welcome?
    private let service: @MainActor (Account) -> SignInService

    init(service: @escaping @MainActor (Account) -> SignInService = { NativeSignIn(account: $0) }) {
        self.service = service
    }

    /// Anything of these is over the screen.
    var isOpen: Bool { window != nil || settings != nil }

    /// The account's button: who is signed in, or the sign-in while nobody is or it has expired.
    func open(_ account: Account) {
        if PolkaAccountStanding(account).isSignedIn { window = .account } else { signIn(account) }
    }

    /// The sign-in, its mail written already when somebody is signed in (AC-23): the assistant's «Войти» too, which also
    /// stands where the API refused a sign-in the iPad still holds.
    func signIn(_ account: Account) {
        let forms = SignInController(service: service(account), mail: account.email ?? "") { [weak self] in
            guard let self else { return }
            self.window = nil
            self.welcome = Welcome(name: PolkaAccountStanding(account).name)
        }
        forms.open(.signIn)
        window = .signIn(forms)
    }

    func closeWindow() {
        if case .signIn(let forms)? = window { forms.close() }
        window = nil
    }

    func openSettings(on section: PolkaSettingsSection = .account) {
        closeWindow()
        settings = section
    }

    func closeSettings() {
        settings = nil
    }
}
