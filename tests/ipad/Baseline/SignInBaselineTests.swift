import XCTest

@testable import MotiffLab

/// The sign-in lines of 1.8 (docs/ux-baseline.md, SIGN-01 and SIGN-02; the plan of 1.8, item с-1, and the lead's decision
/// of р-1; docs/ui-edge-cases.md E-scan-22 and E-sources-3): a sign-in External ID ended is said as «Войдите снова» with
/// «Войти», never as a server that did not answer, and the line of what blocks a new Send shows over a recognition still
/// running, whose progress stays. Taken through what the account, the scan's requests and the recognise panel decide, with
/// MSAL's error as it gives it (its domain and code as MSALError.h names them; the tests do not import MSAL); the sign-in
/// page and the lines' look are the device's.
@MainActor
final class SignInBaselineTests: XCTestCase {
    private let russian = UIText(language: "ru")

    /// SIGN-01: MSAL's «interaction required» (External ID ended the sign-in) is «Войдите снова: вход на этом iPad истёк.»
    /// with «Войти», for a scan, a recording and the library's batch, which pauses on it; the line stays through no
    /// connection and goes once a token comes again; signed out, nothing is to sign in again to; no connection is said
    /// as such.
    func testSIGN01AnEndedSignInSaysSignInAgainNeverAServerThatDidNotAnswer() async {
        let ended = AccessToken.failure(NSError(domain: "MSALErrorDomain", code: -50002))
        XCTAssertEqual(ended, .signInAgain, "MSALErrorInteractionRequired")
        XCTAssertTrue(ended.signInExpired(was: false), "the line shows")
        XCTAssertTrue(AccessToken.offline.signInExpired(was: true), "no connection leaves the line")
        XCTAssertFalse(AccessToken.token("t").signInExpired(was: true), "a token again: the line goes")
        XCTAssertFalse(AccessToken.unavailable.signInExpired(was: false), "a sign-in service failing is no ended sign-in")

        let problem = ScanProblem(token: ended)
        XCTAssertEqual(problem, .signInAgain)
        XCTAssertEqual(problem?.text(russian), "Войдите снова: вход на этом iPad истёк.")
        XCTAssertEqual(ScanProblem.signInAgain.text(UIText(language: "en")), "Sign in again: the sign-in on this iPad has expired.")
        XCTAssertFalse(ScanProblem.signInAgain.failsOnlyItsPage, "every page after would meet it: the batch pauses")
        XCTAssertEqual(ScanProblem(token: .offline)?.text(russian), "Нет связи с интернетом. Проверьте подключение и попробуйте ещё раз.")
        XCTAssertEqual(russian["settings.signIn"], "Войти")
        XCTAssertEqual(russian["recognition.stopped.signInAgain"], "Войдите снова: вход истёк, распознавание на паузе")
        XCTAssertEqual(russian["settings.planSignIn"], "Станет известен, когда вы войдёте снова.")

        let signedOut = Account(options: nil)
        let none = await signedOut.tokenUpdatingSignIn("api://motiff/Scan")
        XCTAssertEqual(none, .signedOut)
        XCTAssertFalse(signedOut.signInExpired, "signed out: no «Войдите снова»")
    }

    /// SIGN-02 (E-sources-3): signed out while a recording or a PDF of the recognise panel is with the server, the line of
    /// what blocks a new Send shows above the job, whose progress and held Send and Cancel stay until it ends; then only
    /// the line is left.
    func testSIGN02SignedOutWhileItReadsTheLineShowsAboveTheJobWhoseProgressStays() {
        XCTAssertTrue(SourcesRecognisePanel.showsSend(blocked: true, busy: true), "the job's progress stays under the line")
        XCTAssertFalse(SourcesRecognisePanel.showsSend(blocked: true, busy: false), "the job ended: the line alone")
        XCTAssertTrue(SourcesRecognisePanel.showsSend(blocked: false, busy: false), "nothing blocks: Send")
    }
}
