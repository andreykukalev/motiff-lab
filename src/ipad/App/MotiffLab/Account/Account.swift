import Foundation
@preconcurrency import MSAL
import UIKit

/// Where players sign in (decision record 0014): the web app's External ID tenant, its app registration and the
/// Motiff Lab API's scopes, in `Account.json` (the same shape and values as the published web app's
/// `appsettings.json`), with one environment's servers (`EnvironmentSetup`). The iPad signs in with MSAL on the
/// registration's iOS redirect, `msauth.<bundle id>://auth` (infra/azure/ipad.ps1).
struct AccountOptions: Decodable, Equatable, Sendable {
    /// https://<domain>.ciamlogin.com/<tenant id>
    var authority: String
    var clientId: String
    /// api://<API client id>/Projects.ReadWrite
    var apiScope: String
    /// api://<API client id>/Scan
    var scanScope: String
    /// The Motiff Lab API's address.
    var api: String
    /// The hosted scan server's address. Only this address gets the player's Scan token.
    var scan: String

    enum CodingKeys: String, CodingKey {
        case authority = "Authority", clientId = "ClientId", apiScope = "ApiScope", scanScope = "ScanScope", api = "Api", scan = "Scan"
    }

    private struct File: Decodable {
        let account: AccountOptions
        enum CodingKeys: String, CodingKey { case account = "Account" }
    }

    var isConfigured: Bool {
        !authority.isEmpty && !clientId.isEmpty && !apiScope.isEmpty && URL(string: api)?.host != nil
    }

    /// Main's options in the app, or nil in a build without sign-in; then nothing about accounts shows.
    static func load(bundle: Bundle = .main) -> AccountOptions? {
        guard let url = bundle.url(forResource: "Account", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let options = try? JSONDecoder().decode(File.self, from: data).account,
              options.isConfigured
        else { return nil }
        return options
    }

    /// The redirect MSAL comes back on, registered for the iOS platform of the app registration.
    static func redirect(bundle: Bundle = .main) -> String {
        "msauth.\(bundle.bundleIdentifier ?? "com.andreykukalev.motifflab")://auth"
    }
}

/// A plan (0018 section 12): what runs on the device is free, what needs the cloud or an AI model is Pro. The names
/// are the servers' (MotiffLab.MusicCore.Accounts.Plans).
enum Plan: String, Sendable, CaseIterable {
    case free
    case pro
}

/// The features that need Pro, by their names in the API's answer.
enum ProFeature: String, Sendable, CaseIterable {
    case scan
    case transcribe
    case saveOnline
    case assistant
}

/// What the API says the player's plan is (`GET /account`):
/// {"plan":"pro","tester":true,"chosen":"free"|null,"features":{"scan":true,…}}.
struct AccountPlan: Equatable, Sendable {
    let plan: Plan
    let isTester: Bool
    let chosen: Plan?
    let features: Set<ProFeature>

    var isPro: Bool { plan == .pro }

    func allows(_ feature: ProFeature) -> Bool { features.contains(feature) }

    static func read(_ data: Data) -> AccountPlan? {
        guard let answer = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let plan = (answer["plan"] as? String).flatMap(Plan.init(rawValue:)) ?? .free
        let tester = answer["tester"] as? Bool ?? false
        let chosen = (answer["chosen"] as? String).flatMap(Plan.init(rawValue:))
        let allowed = answer["features"] as? [String: Any] ?? [:]
        let features = Set(ProFeature.allCases.filter { allowed[$0.rawValue] as? Bool == true })
        return AccountPlan(plan: plan, isTester: tester, chosen: chosen, features: features)
    }
}

/// The name and photo the player chose for their profile (Andrei, 2026-11-06): the API's `/profile`, kept with the
/// account on any plan, as the web app keeps it (Account/CloudAccount.cs). `{"name": "…" | null, "photo": "data:…" | null}`.
struct PlayerProfile: Equatable, Sendable {
    var name: String?
    /// A data URL of a small square picture.
    var photo: String?

    static func read(_ data: Data) -> PlayerProfile? {
        guard let answer = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        func text(_ key: String) -> String? {
            guard let value = answer[key] as? String, !value.isEmpty else { return nil }
            return value
        }
        return PlayerProfile(name: text("name"), photo: text("photo"))
    }

    /// The photo as a picture, or nil.
    var image: UIImage? { Self.image(photo) }

    static func image(_ photo: String?) -> UIImage? {
        guard let photo, let comma = photo.firstIndex(of: ","),
              let data = Data(base64Encoded: String(photo[photo.index(after: comma)...]))
        else { return nil }
        return UIImage(data: data)
    }

    /// The picture's middle square, 256 pixels across, as a JPEG data URL: the web app's size and quality
    /// (Scripts/account/photo.ts), a few tens of kilobytes, so it travels inside the profile itself.
    static func squarePhoto(_ image: UIImage, pixels: CGFloat = 256) -> String? {
        let side = min(image.size.width, image.size.height)
        guard side > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let scale = pixels / side
        let width = image.size.width * scale
        let height = image.size.height * scale
        let square = UIGraphicsImageRenderer(size: CGSize(width: pixels, height: pixels), format: format).image { _ in
            image.draw(in: CGRect(x: (pixels - width) / 2, y: (pixels - height) / 2, width: width, height: height))
        }
        guard let jpeg = square.jpegData(compressionQuality: 0.85) else { return nil }
        return "data:image/jpeg;base64," + jpeg.base64EncodedString()
    }
}

/// Why the player's name and photo were not kept: Main is read only in this build, the
/// API did not take them, or the photo is too large.
enum ProfileNotSaved: Equatable, Sendable {
    case readOnly, failed, photoTooLarge
}

/// The player's account, when the app has sign-in: who is signed in, tokens for the API and the hosted scan server,
/// and the plan the API answers. As in the web app (Account/CloudAccount.cs), a tester's choice of Pro or no Pro is kept
/// on this device and sent with every request to the API and the scan server (`Motiff-Plan`), which trust it only from a
/// tester. Signing in is optional: everything on the device works without it, and the free tier sends nothing anywhere.
/// It talks to one server environment at a time (`EnvironmentSetup`, Andrei 2026-11-12): Main or Test, switched in
/// Settings with the sign-in kept; in a version build Main is read only unless the player allowed writing.
@MainActor
final class Account: ObservableObject {
    static let choiceKey = "ml-test-plan"
    static let planHeader = "Motiff-Plan"
    /// How long an ask for the plan or the profile waits: the API scales to zero, and its cold start takes 25-35 s.
    static let coldStartTimeout: TimeInterval = 60

    /// The signed-in player's name or email, or nil when nobody is signed in.
    @Published private(set) var player: String?
    /// The plan as the API answered it; nil while signed out or when the API could not be reached.
    @Published private(set) var plan: AccountPlan?
    /// Whether the API is being asked for the plan now: Settings says «Проверяю…» rather than "did not answer".
    @Published private(set) var planAsking = false
    /// Whether the last ask for the plan failed (no token, no answer, not 200): only then Settings says "did not answer".
    @Published private(set) var planFailed = false
    /// A tester's choice on this device; nil for the account's own plan.
    @Published private(set) var choice: Plan?
    /// The name and photo the player chose; nil while signed out, before the API answers, or when it cannot be reached.
    @Published private(set) var profile: PlayerProfile?
    @Published private(set) var busy = false
    /// The server environment the app works in now, and whether writing to Main was allowed for this build.
    @Published private(set) var environment: ServerEnvironment
    @Published private(set) var mainWritesAllowed: Bool
    /// Grows each time the Test library is cleared on this iPad (`TestLibrary`), so the library reads its pieces again.
    @Published private(set) var libraryCleared = 0
    /// The player is signed in on this iPad, but the sign-in gives no token any more (`AccessToken.signInAgain`, v1.8 с-1):
    /// «Войдите снова» with «Войти» shows (`SignInAgainLine`) until a token comes again or the player signs in or out.
    @Published private(set) var signInExpired = false

    /// The environments this build knows; nil in a build without sign-in.
    let setup: EnvironmentSetup?
    private var made: MSALPublicClientApplication?
    private let defaults: UserDefaults
    private let session: URLSession
    private var account: MSALAccount?
    /// Counts the asks for the plan, so only the latest one's answer is shown.
    private var planAsks = 0

    init(setup: EnvironmentSetup? = .bundled, defaults: UserDefaults = .standard, session: URLSession = .shared) {
        self.setup = setup
        self.defaults = defaults
        self.session = session
        choice = defaults.string(forKey: Self.choiceKey).flatMap(Plan.init(rawValue:))
        environment = setup.map { $0.current(chosen: defaults.string(forKey: $0.choiceKey)) } ?? .main
        mainWritesAllowed = EnvironmentSetup.mainWritesAllowed(defaults)
    }

    /// An account on one environment's servers only: Main, read and written as in a build from main.
    convenience init(options: AccountOptions?, defaults: UserDefaults = .standard, session: URLSession = .shared) {
        self.init(setup: options.map { EnvironmentSetup(main: $0, test: nil, buildDefault: .main) }, defaults: defaults, session: session)
    }

    /// The sign-in and the servers of the environment the app works in; nil in a build without sign-in.
    var options: AccountOptions? { setup?.options(environment) }

    /// False in a build without sign-in.
    var isAvailable: Bool { setup != nil }

    /// A version build (a commit not in main yet): it starts in Test, and Main is read only there by default.
    var isVersionBuild: Bool { setup?.isVersionBuild == true }

    /// Whether Settings shows the environment row: in a version build, for a tester, or away from the build's default.
    var offersEnvironmentChoice: Bool {
        setup?.offersChoice(current: environment, isTester: plan?.isTester == true) == true
    }

    /// Whether the app may change anything online now: false only in Main in a version build until writing is allowed.
    var writes: Bool { setup?.writes(environment, mainAllowed: mainWritesAllowed) ?? true }

    /// Switches the app to the environment (Settings, after the player confirmed it): from now on the library is that
    /// environment's own project files and sync records, and every request goes to its servers. The sign-in stays (one
    /// tenant); the plan and the profile are asked of the environment's API again.
    func switchEnvironment(to target: ServerEnvironment) async {
        guard let setup, setup.test != nil, target != environment else { return }
        defaults.set(target.rawValue, forKey: setup.choiceKey)
        environment = target
        plan = nil
        profile = nil
        await refreshPlan()
        await refreshProfile()
    }

    /// Allows writing to Main in a version build, for this build only, or takes it back.
    func allowMainWrites(_ allowed: Bool) {
        if allowed {
            defaults.set(EnvironmentSetup.build(), forKey: EnvironmentSetup.mainWritesKey)
        } else {
            defaults.removeObject(forKey: EnvironmentSetup.mainWritesKey)
        }
        mainWritesAllowed = allowed
    }

    /// The signed-in player's copies in the Test database deleted with the API's POST /me/reset (the profile kept there goes
    /// too), for «Очистить всё»; the reset's stamp is kept as applied here at once, so this iPad does not clear again, and
    /// the player's other devices clear their test library at their next sync (`TestReset`). Only in Test and only on
    /// develop's own API (`TestLibrary.deletesOnline`): nothing is ever asked of Main's database.
    func deleteTestCopies() async -> TestLibrary.Online {
        guard player != nil else { return .signedOut }
        guard TestLibrary.deletesOnline(setup, in: environment) else { return .notDevelop }
        guard var request = await apiRequest("me/reset", in: .test) else { return .failed }
        request.httpMethod = "POST"
        request.timeoutInterval = Self.coldStartTimeout
        guard let answer = try? await session.data(for: request), let response = answer.1 as? HTTPURLResponse, response.statusCode == 200
        else { return .failed }
        if let stamp = TestReset.stamp(response.value(forHTTPHeaderField: TestReset.header)) { resetApplied(stamp) }
        if environment == .test { profile = nil }
        return .deleted
    }

    /// Keeps a reset stamp as applied in Test (`TestReset`): after this iPad's own «Очистить всё», or one from another device.
    func resetApplied(_ stamp: Int64) {
        TestReset.record(stamp, in: defaults, environment: .test)
    }

    /// Tells the library that the Test library was cleared.
    func libraryWasCleared() {
        libraryCleared += 1
    }

    /// The name to show: the one the player chose, else the sign-in's; nil when nobody is signed in.
    var shownName: String? { player.map { profile?.name ?? $0 } }

    /// The email the player signs in with, by what MSAL keeps of the sign-in; nil while signed out or when it names none.
    var email: String? { account.flatMap(SignInName.email(of:)) }

    /// Who is signed in, by MSAL's identifier of the account; nil while signed out. An answer asked for one account is
    /// never shown, saved or sent on as another's (E-account-10).
    var accountId: String? { account?.identifier }

    /// MSAL for the tenant, made when first needed, so a failure shows on the sign-in button rather than hiding the
    /// account. Its token cache is in the keychain, which an unsigned build (the iPad workflow's simulator) may not have.
    func client() throws -> MSALPublicClientApplication {
        if let made { return made }
        guard let options else { throw CancellationError() }
        let configuration = MSALPublicClientApplicationConfig(
            clientId: options.clientId, redirectUri: AccountOptions.redirect(), authority: try Self.authority(options))
        // The app's own keychain group, so signing needs no keychain-sharing capability.
        if let bundle = Bundle.main.bundleIdentifier { configuration.cacheConfig.keychainSharingGroup = bundle }
        let application = try MSALPublicClientApplication(configuration: configuration)
        made = application
        return application
    }

    private var application: MSALPublicClientApplication? { try? client() }

    /// The tenant as MSAL sees it: an External ID (CIAM) authority.
    nonisolated static func authority(_ options: AccountOptions) throws -> MSALAuthority {
        guard let url = URL(string: options.authority) else { throw URLError(.badURL) }
        return try MSALCIAMAuthority(url: url)
    }

    /// The player signed in last time, if any, and their plan: the account by the identifier kept at sign-in, as MSAL
    /// advises (https://learn.microsoft.com/entra/msal/objc/migrate-objc-adal-msal), else the first MSAL has. Asked again
    /// when the app comes back while nobody is signed in (`refreshIfMissing`), as the keychain may be locked at a launch
    /// in the background.
    func restore() async {
        #if DEBUG
        // The UI tests' player, signed in to an API pretended on the iPad.
        if let walked = ScreensServer.player, player == nil {
            player = walked
            await refreshPlan()
            await refreshProfile()
            return
        }
        #endif
        guard let application, account == nil, let all = try? application.allAccounts(), !all.isEmpty else { return }
        let kept = defaults.string(forKey: Self.accountKey)
        let first = all.first { $0.identifier != nil && $0.identifier == kept } ?? all[0]
        account = first
        player = defaults.string(forKey: Self.nameKey(first)) ?? SignInName.name(of: first, idToken: nil)
        await refreshPlan()
        await refreshProfile()
    }

    /// Opens External ID's sign-in page in the app's language: only a recognition paused by an expired sign-in still asks
    /// for it (`Recognition.signInAgainThenResume`); «Настройки» sign in with the app's own forms (`NativeSignIn`).
    func signIn() async {
        guard await signInPage() == .signedIn else { return }
        await refreshPlan()
        await refreshProfile()
    }

    /// The page itself: External ID's own, or straight the provider's. Signed in, the player is that account (`adopt`); a page
    /// closed or failed leaves everything as it was.
    func signInPage(_ provider: SignInProvider? = nil) async -> SignInAnswer {
        guard let options, let presenter = Self.presenter(), let application else { return .refused(.unavailable) }
        busy = true
        defer { busy = false }
        let parameters = MSALInteractiveTokenParameters(scopes: [options.apiScope], webviewParameters: MSALWebviewParameters(authPresentationViewController: presenter))
        if !options.scanScope.isEmpty { parameters.extraScopesToConsent = [options.scanScope] }
        parameters.promptType = .selectAccount
        if let provider {
            parameters.domainHint = provider.domainHint
        } else if signInExpired, let account {
            // «Войдите снова»: the same account, as MSAL recovers from interaction required, its email already given.
            parameters.account = account
        }
        // External ID takes both: ui_locales picks the page's language, mkt its market strings.
        let locale = AppLanguage.current == "ru" ? "ru-RU" : "en-US"
        parameters.extraQueryParameters = ["ui_locales": locale, "mkt": locale]
        let (answer, left) = await withCheckedContinuation { (continuation: CheckedContinuation<((MSALAccount, String?)?, Bool), Never>) in
            application.acquireToken(with: parameters) { result, error in
                continuation.resume(returning: (result.map { ($0.account, $0.idToken) }, Self.isLeft(error)))
            }
        }
        guard let (signedIn, idToken) = answer else {
            if left { return .left }
            return .refused(await Connection.isOfflineNow() ? .offline : .providerFailed)
        }
        adopt(signedIn, idToken: idToken)
        return .signedIn
    }

    /// Whether the page ended because the player closed it.
    nonisolated static func isLeft(_ error: Error?) -> Bool {
        guard let error = error as NSError? else { return false }
        return error.domain == MSALErrorDomain && error.code == MSALError.userCanceled.rawValue
    }

    /// The player is this account now: nothing of the one before is shown, and the next launch finds it (`restore`). Another
    /// account signed in over an expired one takes its place, so that signing out never brings the first one back.
    func adopt(_ signedIn: MSALAccount, idToken: String?) {
        if let account, account.identifier != signedIn.identifier { forget(account) }
        account = signedIn
        signInExpired = false
        let name = SignInName.name(of: signedIn, idToken: idToken)
        player = name
        // MSAL keeps the account but not every claim, so the name shown is kept for the next launch.
        defaults.set(name, forKey: Self.nameKey(signedIn))
        defaults.set(signedIn.identifier, forKey: Self.accountKey)
        plan = nil
        profile = nil
    }

    /// Forgets the player's tokens on this device. Their projects stay.
    func signOut() {
        if let account { forget(account) }
        account = nil
        signInExpired = false
        player = nil
        plan = nil
        planFailed = false
        profile = nil
    }

    /// Removes an account's tokens and name from this iPad.
    private func forget(_ account: MSALAccount) {
        guard let application else { return }
        try? application.remove(account)
        defaults.removeObject(forKey: Self.nameKey(account))
        defaults.removeObject(forKey: Self.accountKey)
    }

    /// «Удалить учётную запись» (canvas B-161; the 1.6 plan's decision 14, App Store 5.1.1(v)), once the player confirmed it:
    /// everything they keep online in the environment the app works in goes (the API's DELETE /me: every project, the
    /// playlists and the profile), then they are signed out here. The project files on this iPad stay, and so do its sync records: a piece
    /// here then counts as deleted online, as when another device deleted it, and goes online again only once it changes
    /// (E-settings-5). The sign-in itself (the email and password at External ID) stays: only an administrator of the
    /// tenant may delete it, which the API has no right to yet (infra/README.md). Nothing is asked while signed out or while the account is busy with another request.
    func deleteOnlineData() async -> OnlineDeletion {
        guard player != nil else { return .signedOut }
        guard !busy else { return .busy }
        busy = true
        defer { busy = false }
        return await Self.deleteOnlineData(online, signOut: signOut)
    }

    /// The delete itself, apart from the sign-in it needs: nothing where `online` may not write, and `signOut` only once
    /// the API answered that everything went.
    static func deleteOnlineData(_ online: OnlineProjects, signOut: () -> Void) async -> OnlineDeletion {
        guard online.writable else { return .readOnly }
        guard await online.deleteEverything() else { return .failed }
        signOut()
        return .done
    }

    /// What «Удалить учётную запись» came to (`deleteOnlineData`).
    enum OnlineDeletion: Equatable, Sendable {
        /// Everything online went, and the player is signed out.
        case done
        /// Nothing was asked: nobody is signed in, or another request of the account is under way.
        case signedOut, busy
        /// Main in a version build: the app may not change anything online.
        case readOnly
        /// The API did not do it: the player stays signed in.
        case failed
    }

    /// An access token for the scope without asking the player anything, or why there is none; updates `signInExpired` by
    /// what it came to (a token clears it, «sign in again» sets it, the rest leave it), which `SignInAgainLine`, Settings'
    /// plan and `refreshPlan` read.
    func tokenUpdatingSignIn(_ scope: String) async -> AccessToken {
        #if DEBUG
        if ScreensServer.player != nil { return player == nil ? .signedOut : .token("pretended") }
        #endif
        guard let application, let account, !scope.isEmpty else { return .signedOut }
        let parameters = MSALSilentTokenParameters(scopes: [scope], account: account)
        let outcome = await withCheckedContinuation { (continuation: CheckedContinuation<AccessToken, Never>) in
            application.acquireTokenSilent(with: parameters) { result, error in
                continuation.resume(returning: result.map { AccessToken.token($0.accessToken) } ?? AccessToken.failure(error))
            }
        }
        if player != nil, account.identifier == accountId { signInExpired = outcome.signInExpired(was: signInExpired) }
        return outcome
    }

    /// Asks the API for the plan again; nil when it cannot be reached, and then the app offers no Pro feature.
    /// While it asks, `planAsking`; when it got no plan, `planFailed`. An ask overtaken by a newer one (another
    /// environment, a tester's choice) changes nothing.
    func refreshPlan() async {
        guard let options, player != nil else { return }
        planAsks += 1
        let ask = planAsks
        planAsking = true
        planFailed = false
        let asked = accountId
        let answer = await fetch("account", options: options)
        guard ask == planAsks else { return }
        planAsking = false
        guard player != nil, asked == accountId else { return }
        // An expired sign-in is said as such (`signInExpired`), never as an API that did not answer (v1.8 с-1).
        if let answer, let read = AccountPlan.read(answer) { plan = read } else { planFailed = !signInExpired }
    }

    /// Asks again for what is missing (Settings opens, the app comes back): the plan when there is none and no ask is under
    /// way, the profile when there is none; while nobody is signed in, the sign-in MSAL keeps (`restore`).
    func refreshIfMissing() async {
        guard player != nil else { return await restore() }
        if plan == nil && !planAsking { await refreshPlan() }
        if profile == nil { await refreshProfile() }
    }

    /// The API's answer at the path with the player's token, waiting long enough for a cold start; nil without a token
    /// or a 200.
    private func fetch(_ path: String, options: AccountOptions) async -> Data? {
        guard let token = await tokenUpdatingSignIn(options.apiScope).value, var request = request(path: path, token: token) else { return nil }
        request.timeoutInterval = Self.coldStartTimeout
        guard let answer = try? await session.data(for: request), (answer.1 as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return answer.0
    }

    /// Whether the signed-in player may use the feature; false when signed out.
    func allows(_ feature: ProFeature) -> Bool { plan?.allows(feature) == true }

    /// Asks the API for the player's profile again, true once it was read; it stays as it was when the API cannot be reached.
    @discardableResult
    func refreshProfile() async -> Bool {
        let asked = accountId
        guard let options, player != nil, let answer = await fetch("profile", options: options), player != nil, asked == accountId else { return false }
        profile = PlayerProfile.read(answer)
        return profile != nil
    }

    /// Keeps the player's name and photo (nil clears either); nil when kept, else what went wrong.
    func saveProfile(name: String?, photo: String?) async -> ProfileNotSaved? {
        guard writes else { return .readOnly }
        let asked = accountId
        guard let options, player != nil, let token = await tokenUpdatingSignIn(options.apiScope).value,
              var request = request(path: "profile", token: token)
        else { return .failed }
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = ["name": name.map { $0 as Any } ?? NSNull(), "photo": photo.map { $0 as Any } ?? NSNull()]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        guard let answer = try? await session.data(for: request), let status = (answer.1 as? HTTPURLResponse)?.statusCode else {
            return .failed
        }
        guard status == 200, let saved = PlayerProfile.read(answer.0) else {
            return status == 413 ? .photoTooLarge : .failed
        }
        if asked == accountId { profile = saved }
        return nil
    }

    /// Switches a tester between Pro and no Pro (nil: the account's own plan), and asks the API again.
    func choose(_ plan: Plan?) async {
        choice = plan
        if let plan { defaults.set(plan.rawValue, forKey: Self.choiceKey) } else { defaults.removeObject(forKey: Self.choiceKey) }
        self.plan = nil
        await refreshPlan()
    }

    /// A request to the API with the player's token and a tester's choice.
    func request(path: String, token: String) -> URLRequest? {
        guard let options, let base = URL(string: options.api.hasSuffix("/") ? options.api : options.api + "/"),
              let url = URL(string: path, relativeTo: base)
        else { return nil }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        addPlanChoice(to: &request)
        return request
    }

    /// A request to the API with a token for its scope, got without asking the player anything; nil when nobody is
    /// signed in or there is no token. Given an environment, nil once the app works in another one, so nothing meant for
    /// one database reaches the other; given an account, nil once another one is signed in.
    func apiRequest(_ path: String, in environment: ServerEnvironment? = nil, as account: String? = nil) async -> URLRequest? {
        let expected = environment ?? self.environment
        let asked = account ?? accountId
        guard let options, player != nil, expected == self.environment, asked == accountId,
              let token = await tokenUpdatingSignIn(options.apiScope).value, expected == self.environment, asked == accountId
        else { return nil }
        return request(path: path, token: token)
    }

    /// The projects the player saved online in the environment the app works in now, with their token on any plan (0014):
    /// listed, fetched and sent by the sync (version 0.2, `CloudSync`), never deleted from the iPad (but for clearing the test
    /// library in Test, `deleteTestCopies`). Its requests stop once
    /// the app switches environment or another account signs in, and it sends nothing where the app may not write (Main in a version build). In Test on
    /// develop's API it also hears of «Очистить всё» from another device (`TestReset`).
    var online: OnlineProjects {
        let environment = self.environment
        let account = accountId
        let resets: Int64? = TestReset.applies(setup, in: environment) ? TestReset.applied(defaults, in: environment) : nil
        return OnlineProjects(
            session: session, request: { [weak self] path in await self?.apiRequest(path, in: environment, as: account) }, writable: writes, resetApplied: resets)
    }

    /// The assistant's relay on the API in the environment the app works in now, with the player's token (#582 item 17):
    /// nothing is sent while nobody is signed in, and its requests stop once the app switches environment.
    var assistant: AssistantRelay {
        let environment = self.environment
        return AssistantRelay(session: session, request: { [weak self] path in await self?.apiRequest(path, in: environment) }, noRequest: { [weak self] in
            guard let self, player != nil, !signInExpired else { return .notSignedIn }
            return await Connection.isOfflineNow() ? .offline : .unreachable
        })
    }

    /// Adds a tester's choice to a request for the API or the hosted scan server; nothing when there is none.
    func addPlanChoice(to request: inout URLRequest) {
        if let choice { request.setValue(choice.rawValue, forHTTPHeaderField: Self.planHeader) }
    }

    /// The signed-in account's MSAL identifier, which `restore` looks it up by.
    static let accountKey = "ml-account-id"

    private static func nameKey(_ account: MSALAccount) -> String {
        "ml-account-name." + (account.identifier ?? "")
    }

    /// The view controller on top, which presents the sign-in page.
    private static func presenter() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        var top = scene?.keyWindow?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}
