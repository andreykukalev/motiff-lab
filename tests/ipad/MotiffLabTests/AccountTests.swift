import XCTest
import UIKit
@testable import MotiffLab

/// Sign-in and the plan (0014, 0018 section 12): the web app's tenant and API, the iOS redirect the registration
/// knows, the API's answer read as the web app reads it, and a tester's choice sent with every request.
@MainActor
final class AccountTests: XCTestCase {
    func testTheAppSignsInWhereTheWebAppDoes() throws {
        let options = try XCTUnwrap(AccountOptions.load(), "Account.json is in the app and complete")
        XCTAssertEqual(URL(string: options.authority)?.host, "motifflab.ciamlogin.com")
        XCTAssertTrue(options.apiScope.hasSuffix("/Projects.ReadWrite"))
        XCTAssertTrue(options.scanScope.hasSuffix("/Scan"))
        XCTAssertEqual(URL(string: options.api)?.scheme, "https")
        XCTAssertNoThrow(try Account.authority(options), "MSAL takes the External ID authority")
        XCTAssertTrue(Account(options: options).isAvailable)
        // MSAL keeps its tokens in the keychain, which an unsigned simulator build cannot use: shown, not checked.
        do {
            _ = try Account(options: options).client()
            print("MSAL-CLIENT ready")
        } catch {
            print("MSAL-CLIENT \(error)")
        }
    }

    func testSignInComesBackOnTheRegisteredRedirect() throws {
        let bundle = try XCTUnwrap(Bundle.main.bundleIdentifier)
        XCTAssertEqual(AccountOptions.redirect(), "msauth.\(bundle)://auth")
        let types = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]])
        let schemes = types.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
        XCTAssertTrue(schemes.contains("msauth.\(bundle)"), "\(schemes)")
        let queried = Bundle.main.object(forInfoDictionaryKey: "LSApplicationQueriesSchemes") as? [String] ?? []
        XCTAssertEqual(Set(queried), ["msauthv2", "msauthv3"])
    }

    func testThePlanIsReadAsTheAPIAnswersIt() throws {
        let tester = try XCTUnwrap(AccountPlan.read(Data(#"{"plan":"free","tester":true,"chosen":"free","features":{"scan":false,"transcribe":false,"saveOnline":false,"assistant":false}}"#.utf8)))
        XCTAssertEqual(tester, AccountPlan(plan: .free, isTester: true, chosen: .free, features: []))
        let pro = try XCTUnwrap(AccountPlan.read(Data(#"{"plan":"pro","tester":false,"chosen":null,"features":{"scan":true,"transcribe":true,"saveOnline":true,"assistant":true}}"#.utf8)))
        XCTAssertTrue(pro.isPro)
        XCTAssertNil(pro.chosen)
        XCTAssertEqual(pro.features, Set(ProFeature.allCases))
        XCTAssertNil(AccountPlan.read(Data("not json".utf8)))
    }

    func testATestersChoiceTravelsWithEveryRequest() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "AccountTests"))
        defaults.removePersistentDomain(forName: "AccountTests")
        let options = try XCTUnwrap(AccountOptions.load())
        let account = Account(options: options, defaults: defaults)
        XCTAssertFalse(account.allows(.scan), "signed out: no Pro feature")

        let plain = try XCTUnwrap(account.request(path: "account", token: "t"))
        XCTAssertEqual(plain.url?.absoluteString, options.api + "/account")
        XCTAssertEqual(plain.value(forHTTPHeaderField: "Authorization"), "Bearer t")
        XCTAssertNil(plain.value(forHTTPHeaderField: Account.planHeader))

        await account.choose(.free)
        XCTAssertEqual(account.request(path: "account", token: "t")?.value(forHTTPHeaderField: "Motiff-Plan"), "free")
        XCTAssertEqual(Account(options: options, defaults: defaults).choice, .free, "kept on this device")

        await account.choose(nil)
        XCTAssertNil(account.request(path: "account", token: "t")?.value(forHTTPHeaderField: "Motiff-Plan"))
        XCTAssertNil(defaults.string(forKey: Account.choiceKey))
    }

    func testThePlayerIsNamedAsTheWebAppNamesThem() {
        // {"name":"Андрей","emails":["a@example.com"]} as a JWT payload, base64url without padding.
        let payload = Data(#"{"name":"Андрей","emails":["a@example.com"]}"#.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        let claims = Account.tokenClaims("e30.\(payload).sig")
        XCTAssertEqual(Account.displayName(claims, username: "unknown"), "Андрей")
        XCTAssertEqual(Account.displayName(["emails": ["a@example.com"]], username: "unknown"), "a@example.com")
        XCTAssertEqual(Account.displayName([:], username: "unknown"), "")
        XCTAssertEqual(Account.displayName([:], username: "a@example.com"), "a@example.com")
        XCTAssertEqual(Account.displayName(["name": "unknown", "email": "a@example.com"], username: "unknown"), "a@example.com")
        XCTAssertTrue(Account.tokenClaims("not a token").isEmpty)
    }

    /// Signed out, nothing is asked again and Settings shows no "did not answer"; a cold start gets a minute.
    func testSignedOutAsksNothingAgain() async throws {
        let account = Account(options: try XCTUnwrap(AccountOptions.load()))
        await account.refreshIfMissing()
        await account.refreshPlan()
        XCTAssertNil(account.plan)
        XCTAssertFalse(account.planAsking)
        XCTAssertFalse(account.planFailed)
        XCTAssertGreaterThanOrEqual(Account.coldStartTimeout, 60)
    }

    /// v1.8 с-1: External ID ends an email one-time passcode sign-in after 24 hours, and MSAL then answers «interaction
    /// required»; that is «Войдите снова» with «Войти», never a server that did not answer. No connection, and any other
    /// error (MSAL's internal ones, the sign-in service failing), are said as such and leave the sign-in as it was.
    func testASilentTokenThatNeedsTheSignInAgainIsToldApartFromNoConnectionAndOtherErrors() async {
        // MSAL's domain and codes as MSALError.m and MSALError.h name them (the tests do not import MSAL).
        let msal = "MSALErrorDomain"
        XCTAssertEqual(AccessToken.failure(NSError(domain: msal, code: -50002)), .signInAgain, "MSALErrorInteractionRequired")
        XCTAssertEqual(AccessToken.failure(NSError(domain: msal, code: -50003)), .signInAgain, "MSALErrorServerDeclinedScopes")
        XCTAssertEqual(AccessToken.failure(nil), .signInAgain)
        XCTAssertEqual(AccessToken.failure(NSError(domain: msal, code: -50000)), .unavailable, "MSALErrorInternal: not handled as a sign-in")
        XCTAssertEqual(AccessToken.failure(NSError(domain: msal, code: -50006)), .unavailable, "MSALErrorServerError: tried again")
        XCTAssertEqual(AccessToken.failure(URLError(.notConnectedToInternet)), .offline, "MSAL passes the system's error on")
        XCTAssertEqual(AccessToken.failure(URLError(.timedOut)), .unavailable, "the sign-in service slow: tried again")

        XCTAssertTrue(AccessToken.signInAgain.signInExpired(was: false))
        XCTAssertFalse(AccessToken.token("t").signInExpired(was: true), "a token again: the line goes")
        XCTAssertTrue(AccessToken.offline.signInExpired(was: true), "no connection says nothing new")
        XCTAssertFalse(AccessToken.offline.signInExpired(was: false))
        XCTAssertFalse(AccessToken.unavailable.signInExpired(was: false), "a failing service is no expired sign-in")
        XCTAssertEqual(AccessToken.token("t").value, "t")
        XCTAssertNil(AccessToken.signInAgain.value)

        XCTAssertNil(ScanProblem(token: .token("t")))
        XCTAssertEqual(ScanProblem(token: .signedOut), .signIn)
        XCTAssertEqual(ScanProblem(token: .signInAgain), .signInAgain)
        XCTAssertEqual(ScanProblem(token: .offline), .offline)
        XCTAssertEqual(ScanProblem(token: .unavailable), .signInUnavailable)

        let signedOut = Account(options: nil)
        let none = await signedOut.tokenUpdatingSignIn("api://motiff/Scan")
        XCTAssertEqual(none, .signedOut)
        XCTAssertFalse(signedOut.signInExpired, "signed out: nothing to sign in again to")
        for language in ["en", "ru"] {
            let text = UIText(language: language)
            for key in ["account.signInAgain", "settings.planSignIn", "recognition.stopped.signInAgain", "recognition.stopped.signInUnavailable", "scan.offline", "scan.signInUnavailable"] {
                XCTAssertNotEqual(text[key], key, "\(language): \(key)")
            }
        }
        XCTAssertEqual(UIText(language: "ru")["account.signInAgain"], "Войдите снова: вход на этом iPad истёк.")
    }

    func testABuildWithoutSignInShowsNoAccount() {
        XCTAssertFalse(Account(options: nil).isAvailable)
        let empty = AccountOptions(authority: "", clientId: "", apiScope: "", scanScope: "", api: "", scan: "")
        XCTAssertFalse(empty.isConfigured)
    }

    /// The profile (Andrei, 2026-11-06): read as the API answers it, and a photo cut to a 256-pixel JPEG square as on the web.
    func testTheProfilesPhotoIsTheMiddleSquareOfThePicture() throws {
        let read = try XCTUnwrap(PlayerProfile.read(Data(#"{"name":"Андрей","photo":null}"#.utf8)))
        XCTAssertEqual(read, PlayerProfile(name: "Андрей", photo: nil))
        XCTAssertNil(read.image)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let wide = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 300), format: format).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 600, height: 300))
        }
        let photo = try XCTUnwrap(PlayerProfile.squarePhoto(wide))
        XCTAssertTrue(photo.hasPrefix("data:image/jpeg;base64,"))
        XCTAssertLessThan(photo.count, 200 * 1024 * 4 / 3, "small enough for the API")
        let square = try XCTUnwrap(PlayerProfile(name: nil, photo: photo).image)
        XCTAssertEqual(square.size.width * square.scale, 256)
        XCTAssertEqual(square.size.height * square.scale, 256)
        XCTAssertEqual(PlayerAvatar.initial("андрей"), "А")
        XCTAssertEqual(PlayerAvatar.initial(""), "?")
    }
}
