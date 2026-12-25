import Foundation
@preconcurrency import MSAL

/// Signing in inside the app (canvas AC-04, AC-05, AC-15) with MSAL's native authentication, the server-driven flow
/// (https://learn.microsoft.com/entra/identity-platform/tutorial-native-authentication-ios-macos-sign-in): the same app
/// registration, tenant and keychain group as `Account.client`, so the account it signs in is the one the app asks tokens
/// for. The tenant lets the app use it only once `infra/azure/ipad.ps1` has run; until then every step is `.notEnabled`. Google,
/// Microsoft and Apple have no native flow: they sign in on their page (`Account.signInPage`).
@MainActor
final class NativeSignIn: SignInService {
    /// Where a flow waits, for the next step.
    private enum Held {
        case code(MSALNativeAuthCodeRequiredState)
        case password(MSALNativeAuthPasswordRequiredState)
        case newPassword(MSALNativeAuthNewPasswordRequiredState)
    }

    /// Nil in a build without sign-in: every step is then `.unavailable`.
    private let options: AccountOptions?
    /// Gives the app the account signed in, with its ID token.
    private let adopt: (MSALAccount, String?) -> Void
    /// Signs in on a provider's page, which gives the app the account itself.
    private let page: @MainActor (SignInProvider) async -> SignInAnswer
    private var made: MSALNativeAuthPublicClientApplication?
    /// Kept until a newer flow gives its own, so a code asked for again without success leaves the first one usable.
    private var held: Held?
    /// Counts the flows begun: an answer of an older one does not move `held`.
    private var flows = 0
    /// Kept while their steps run.
    private var listeners: Set<SignInListener> = []

    init(options: AccountOptions?, adopt: @escaping (MSALAccount, String?) -> Void,
         page: @escaping @MainActor (SignInProvider) async -> SignInAnswer) {
        self.options = options
        self.adopt = adopt
        self.page = page
    }

    /// Signs in `account`. Its plan and profile are asked for beside the answer, as the API may take half a minute to wake.
    convenience init(account: Account) {
        let refresh: @MainActor () -> Void = { [weak account] in
            Task {
                await account?.refreshPlan()
                await account?.refreshProfile()
            }
        }
        self.init(options: account.options, adopt: { [weak account] signedIn, idToken in
            account?.adopt(signedIn, idToken: idToken)
            refresh()
        }, page: { [weak account] provider in
            let answer = await account?.signInPage(provider) ?? .refused(.unavailable)
            if answer == .signedIn { refresh() }
            return answer
        })
    }

    private var scopes: [String]? { options.map { [$0.apiScope] } }

    func signIn(_ mail: String) async -> SignInAnswer {
        let parameters = MSALNativeAuthSignInParametersV2(username: mail)
        parameters.scopes = scopes
        return await start { $0.signInV2(parameters: parameters, delegate: $1) }
    }

    func signIn(with provider: SignInProvider) async -> SignInAnswer { await page(provider) }

    func create(_ mail: String) async -> SignInAnswer {
        let parameters = MSALNativeAuthSignUpParametersV2(username: mail)
        parameters.scopes = scopes
        return await start(creating: true) { $0.signUpV2(parameters: parameters, delegate: $1) }
    }

    func resetPassword(_ mail: String) async -> SignInAnswer {
        let parameters = MSALNativeAuthResetPasswordParametersV2(username: mail)
        parameters.scopes = scopes
        return await start { $0.resetPasswordV2(parameters: parameters, delegate: $1) }
    }

    func submit(code: String) async -> SignInAnswer {
        guard case .code(let state) = held else { return .refused(.unavailable) }
        return await go { state.submitCode(code, delegate: $0) }
    }

    func submit(password: String) async -> SignInAnswer {
        switch held {
        case .password(let state): return await go { state.submitPassword(password, delegate: $0) }
        case .newPassword(let state): return await go { state.submitNewPassword(password, delegate: $0) }
        case .code, nil: return .refused(.unavailable)
        }
    }

    private func start(creating: Bool = false, _ step: (MSALNativeAuthPublicClientApplication, SignInListener) -> Void) async -> SignInAnswer {
        flows += 1
        guard let application = try? client() else { return .refused(.unavailable) }
        return await go(creating: creating) { step(application, $0) }
    }

    /// One step and those that need nothing of the player: which way to prove who they are, and signing in once the
    /// account or its password is made. `creating` a new account with a mail that has one, MSAL turns to signing in to it and
    /// asks which way: the new password must not go there.
    private func go(creating: Bool = false, _ step: (SignInListener) -> Void) async -> SignInAnswer {
        let flow = flows
        var heard = await hear(step)
        while true {
            switch heard {
            case .choose(_, .signIn) where creating:
                return .refused(.accountExists)
            case .choose(let state, let scenario):
                guard let method = Self.method(state.authMethods, scenario) else { return .refused(.unavailable) }
                heard = await hear { state.selectAuthMethod(method, delegate: $0) }
            case .created(let state):
                heard = await hear { state.signIn(delegate: $0) }
            case .passwordChanged(let state):
                heard = await hear { state.signIn(delegate: $0) }
            case .signedIn(let result):
                hold(nil, of: flow)
                adopt(result.account, result.idToken)
                return .signedIn
            case .code(let state):
                hold(.code(state), of: flow)
                return .code(sentTo: state.sentTo)
            case .password(let state):
                hold(.password(state), of: flow)
                return .password
            case .newPassword(let state):
                hold(.newPassword(state), of: flow)
                return .password
            case .exists:
                return .refused(.accountExists)
            case .failed(let error, let scenario):
                // A code or password refused leaves the flow where it was: the next one goes to the same step.
                let problem = Self.problem(error, scenario)
                if problem == .unavailable, await Connection.isOfflineNow() { return .refused(.offline) }
                return .refused(problem)
            }
        }
    }

    private func hold(_ next: Held?, of flow: Int) {
        if flow == flows { held = next }
    }

    private func hear(_ step: (SignInListener) -> Void) async -> SignInListener.Heard {
        var listener: SignInListener?
        defer { if let listener { listeners.remove(listener) } }
        return await withCheckedContinuation { (continuation: CheckedContinuation<SignInListener.Heard, Never>) in
            let made = SignInListener { continuation.resume(returning: $0) }
            listener = made
            listeners.insert(made)
            step(made)
        }
    }

    private func client() throws -> MSALNativeAuthPublicClientApplication {
        if let made { return made }
        guard let options else { throw URLError(.badURL) }
        let configuration = MSALNativeAuthPublicClientApplicationConfig(
            clientId: options.clientId, authority: try Account.authority(options), challengeTypes: [])
        configuration.redirectUri = AccountOptions.redirect()
        if let bundle = Bundle.main.bundleIdentifier { configuration.cacheConfig.keychainSharingGroup = bundle }
        let application = try MSALNativeAuthPublicClientApplication(nativeAuthConfiguration: configuration)
        made = application
        return application
    }

    /// The password to sign in with where the account has one; a code to the mail otherwise.
    private static func method(_ offered: [MSALAuthMethod], _ scenario: MSALNativeAuthFlowScenario) -> MSALAuthMethod? {
        let password = scenario == .signIn ? offered.first { $0.channelTargetType.isPasswordType } : nil
        return password ?? offered.first { $0.channelTargetType.isEmailType }
    }

    /// AADSTS55113, "Native Authentication is not enabled on the Client".
    private static let notEnabledCode = 55113
    /// AADSTS50053, the account is locked after too many wrong passwords
    /// (https://learn.microsoft.com/entra/identity-platform/reference-error-codes).
    private static let lockedCode = 50053

    private static func problem(_ error: MSALNativeAuthFlowError, _ scenario: MSALNativeAuthFlowScenario) -> SignInProblem {
        if error.errorCodes.contains(lockedCode) { return .tooManyTries }
        if error.isInvalidPassword { return scenario == .signIn ? .wrongPassword : .passwordRule }
        if error.isUserNotFound { return scenario == .signIn ? .wrongPassword : .noAccount }
        if error.isInvalidCode { return .wrongCode }
        if error.isInvalidUsername { return .badMail }
        if error.errorCodes.contains(notEnabledCode) { return .notEnabled }
        if error.isBrowserRequired { return .otherWay }
        return .unavailable
    }
}

/// MSAL's callbacks of one step as one value: the first one heard.
@MainActor
private final class SignInListener: NSObject {
    enum Heard {
        case signedIn(MSALNativeAuthUserAccountResult)
        case code(MSALNativeAuthCodeRequiredState)
        case password(MSALNativeAuthPasswordRequiredState)
        case newPassword(MSALNativeAuthNewPasswordRequiredState)
        case choose(MSALNativeAuthAuthMethodSelectionRequiredState, MSALNativeAuthFlowScenario)
        case created(MSALNativeAuthSignInAfterSignUpState)
        case passwordChanged(MSALNativeAuthSignInAfterResetPasswordState)
        /// A new account asked for with a mail that has one.
        case exists
        case failed(MSALNativeAuthFlowError, MSALNativeAuthFlowScenario)
    }

    private var tell: ((Heard) -> Void)?

    init(_ tell: @escaping (Heard) -> Void) {
        self.tell = tell
    }

    private func heard(_ heard: Heard) {
        tell?(heard)
        tell = nil
    }
}

extension SignInListener: MSALNativeAuthFlowDelegate {
    func onFlowCompleted(result: MSALNativeAuthUserAccountResult, scenario: MSALNativeAuthFlowScenario) { heard(.signedIn(result)) }
    func onFlowError(error: MSALNativeAuthFlowError, scenario: MSALNativeAuthFlowScenario) { heard(.failed(error, scenario)) }
}

extension SignInListener: MSALNativeAuthCodeRequiredDelegate, MSALNativeAuthExistingAccountCodeRequiredDelegate {
    func onCodeRequired(state: MSALNativeAuthCodeRequiredState, scenario: MSALNativeAuthFlowScenario) { heard(.code(state)) }
    func onExistingAccountCodeRequired(state: MSALNativeAuthExistingAccountCodeRequiredState, scenario: MSALNativeAuthFlowScenario) {
        heard(.exists)
    }
}

extension SignInListener: MSALNativeAuthPasswordRequiredDelegate, MSALNativeAuthExistingAccountPasswordRequiredDelegate,
    MSALNativeAuthNewPasswordRequiredDelegate {
    func onPasswordRequired(state: MSALNativeAuthPasswordRequiredState, scenario: MSALNativeAuthFlowScenario) { heard(.password(state)) }
    func onExistingAccountPasswordRequired(
        state: MSALNativeAuthExistingAccountPasswordRequiredState, scenario: MSALNativeAuthFlowScenario) { heard(.exists) }
    func onNewPasswordRequired(state: MSALNativeAuthNewPasswordRequiredState, scenario: MSALNativeAuthFlowScenario) {
        heard(.newPassword(state))
    }
}

extension SignInListener: MSALNativeAuthAuthMethodSelectionRequiredDelegate, MSALNativeAuthSignInAfterSignUpRequiredDelegate,
    MSALNativeAuthSignInAfterResetPasswordRequiredDelegate {
    func onAuthMethodSelectionRequired(state: MSALNativeAuthAuthMethodSelectionRequiredState, scenario: MSALNativeAuthFlowScenario) {
        heard(.choose(state, scenario))
    }
    func onSignInAfterSignUpRequired(state: MSALNativeAuthSignInAfterSignUpState, scenario: MSALNativeAuthFlowScenario) {
        heard(.created(state))
    }
    func onSignInAfterResetPasswordRequired(state: MSALNativeAuthSignInAfterResetPasswordState, scenario: MSALNativeAuthFlowScenario) {
        heard(.passwordChanged(state))
    }
}
