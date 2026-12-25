import Foundation

/// The sign-in service as the app's own forms ask it (canvas AC-04, AC-05, AC-15), one step at a time: MSAL's native
/// authentication in the app (`NativeSignIn`), a stand-in in the tests. Between the steps the service holds where the
/// flow stands; the password goes through it and is never kept, logged or put in an answer.
@MainActor
protocol SignInService: AnyObject {
    /// Starts signing in: `.password`, or `.code` for an account made before passwords (its code is already on its way).
    func signIn(_ mail: String) async -> SignInAnswer
    /// Signs in, or makes the account the first time, on the provider's own page over the app: `.signedIn`, or `.left` when
    /// the player closed the page.
    func signIn(with provider: SignInProvider) async -> SignInAnswer
    /// Starts a new account: `.code`, sent to the mail.
    func create(_ mail: String) async -> SignInAnswer
    /// Starts a new password: `.code`, sent to the mail.
    func resetPassword(_ mail: String) async -> SignInAnswer
    /// The code from the mail: `.password` for a new account or a new password, `.signedIn` for signing in.
    func submit(code: String) async -> SignInAnswer
    /// The password asked for: `.signedIn` when it is taken.
    func submit(password: String) async -> SignInAnswer
}

/// Who else may vouch for a player: the tenant's identity providers (infra/README.md, «Sign-in through Google, Microsoft and
/// Apple»). An account made through one is not the account of the same mail with a password: External ID does not join them.
enum SignInProvider: String, Sendable, CaseIterable {
    case apple, google, microsoft

    /// What takes External ID's page straight to the provider's
    /// (https://learn.microsoft.com/entra/external-id/customers/concept-authentication-methods-customers#issuer-acceleration).
    var domainHint: String {
        switch self {
        case .apple, .google: rawValue
        // The tenant's custom provider, by the domain of its issuer.
        case .microsoft: "login.live.com"
        }
    }
}

/// What the sign-in service answered a step.
enum SignInAnswer: Equatable, Sendable {
    /// The account has the player already (`Account.adopt`).
    case signedIn
    case password
    /// A code was sent, to the mail as the service shows it.
    case code(sentTo: String)
    /// The player closed the provider's page: nothing went wrong and nothing changed.
    case left
    case refused(SignInProblem)
}

/// Why a form did not go on: the service's answer, or a field left empty.
enum SignInProblem: String, Equatable, Sendable, CaseIterable {
    case mailMissing, passwordMissing, codeMissing
    /// The mail or the password does not fit; which one is not told apart, so a stranger learns nothing of the accounts.
    case wrongPassword
    /// A new password the service's rule refuses.
    case passwordRule
    /// A code that is wrong or too old.
    case wrongCode
    /// Too many wrong passwords in a row: the service takes none for a while, and does not say for how long.
    case tooManyTries
    case noAccount
    case accountExists
    case badMail
    case offline
    /// The tenant does not take the app's own forms yet (infra/azure/ipad.ps1): nothing the player types would help.
    case notEnabled
    /// The service wants its page for this mail: the account signs in another way, through a provider.
    case otherWay
    /// A provider's page ended with an error.
    case providerFailed
    /// The service did not answer, failed, or refused what was typed for a reason it does not tell (MSAL's `generalError`).
    case unavailable
    /// The same said of a code, and of a new password after its code was taken: some passwords the service bans come so.
    case codeNotTaken, newPasswordNotTaken
}

extension SignInAnswer {
    /// A refusal with no reason told, said as what it was that was not taken.
    func unexplained(as problem: SignInProblem) -> SignInAnswer {
        self == .refused(.unavailable) ? .refused(problem) : self
    }
}
