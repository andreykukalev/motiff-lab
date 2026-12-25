import SwiftUI

/// How the account stands, as its button shows and says it (kit rules, «Три вида одной кнопки»; canvas AC-01, AC-02, AC-23).
enum PolkaAccountStanding: Equatable {
    case signedOut
    /// Signed in, or signed in until the sign-in expired, by the name or else the mail; "" while neither is known.
    case signedIn(String), expired(String)

    @MainActor
    init(_ account: Account) {
        self.init(name: account.shownName, email: account.email, expired: account.signInExpired)
    }

    /// `name` is nil while nobody is signed in.
    init(name: String?, email: String?, expired: Bool) {
        guard let name else {
            self = .signedOut
            return
        }
        let shown = name.isEmpty ? email ?? "" : name
        self = expired ? .expired(shown) : .signedIn(shown)
    }

    /// Whose account it is; "" for nobody's.
    var name: String {
        switch self {
        case .signedOut: ""
        case .signedIn(let name), .expired(let name): name
        }
    }

    /// Signed in with a sign-in that has not expired.
    var isSignedIn: Bool {
        if case .signedIn = self { true } else { false }
    }

    /// The words on the button.
    func title(_ text: UIText) -> String {
        switch self {
        case .signedOut: text["polkaSettings.account.signIn"]
        case .signedIn(let name): name.isEmpty ? text["polkaSettings.account.noName"] : name
        case .expired: text["polkaAccount.signInAgain"]
        }
    }

    /// What VoiceOver says of it: the state too, which the button shows by its look.
    func spoken(_ text: UIText) -> String {
        switch self {
        case .signedOut: text["polkaAccount.signIn.spoken"]
        case .signedIn(let name): name.isEmpty ? text["polkaAccount.signedIn.noName.spoken"] : text.format("polkaAccount.signedIn.spoken", name)
        case .expired(let name): name.isEmpty ? text["polkaAccount.expired.noName.spoken"] : text.format("polkaAccount.expired.spoken", name)
        }
    }
}

/// The foot of «Ещё» of the notes and of a PDF (kit rules, «Где кнопка»; canvas AC-01, AC-02): the account's button and
/// «Настройки», which PolkaMoreGroups lays beside each other or one under the other.
@MainActor
struct PolkaMoreFoot {
    let text: UIText
    /// Opens «Настройки» over the piece.
    let openSettings: () -> Void
    let close: () -> Void

    var account: some View { PolkaAccountMoreRow(text: text, close: close) }

    var settings: some View {
        PolkaMoreRow(title: text["polkaLibrary.settings"], sign: .icon(.gear), close: close, action: openSettings)
            .accessibilityIdentifier("ml-more-settings")
    }
}

/// The account's button in «Ещё»: the person's sign and «Войти», or the photo or initials and the name. Not there in a build
/// without sign-in.
private struct PolkaAccountMoreRow: View {
    let text: UIText
    let close: () -> Void
    @EnvironmentObject private var account: Account
    @EnvironmentObject private var windows: PolkaAccountWindows

    var body: some View {
        if account.isAvailable {
            let standing = PolkaAccountStanding(account)
            PolkaMoreRow(title: standing.title(text), spoken: standing.spoken(text),
                         sign: standing == .signedOut ? .icon(.user) : .person(photo: account.profile?.photo, name: standing.name), close: close) {
                windows.open(account)
            }
            .accessibilityIdentifier("ml-more-account")
        }
    }
}
