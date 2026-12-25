import XCTest
@testable import MotiffLab

/// The sign-in service as these tests answer it: its answers in turn, and every step asked, passwords and codes too.
@MainActor
final class FakeSignIn: SignInService {
    var answers: [SignInAnswer] = []
    private(set) var asked: [String] = []
    /// Runs while a step waits for its answer.
    var meanwhile: (() -> Void)?

    private func answer(_ step: String) -> SignInAnswer {
        asked.append(step)
        meanwhile?()
        return answers.isEmpty ? .refused(.unavailable) : answers.removeFirst()
    }

    func signIn(_ mail: String) async -> SignInAnswer { answer("signIn \(mail)") }
    func signIn(with provider: SignInProvider) async -> SignInAnswer { answer("page \(provider.rawValue)") }
    func create(_ mail: String) async -> SignInAnswer { answer("create \(mail)") }
    func resetPassword(_ mail: String) async -> SignInAnswer { answer("reset \(mail)") }
    func submit(code: String) async -> SignInAnswer { answer("code \(code)") }
    func submit(password: String) async -> SignInAnswer { answer("password \(password)") }
}

/// The app's own sign-in forms (canvas AC-04…AC-15; kit rules, «Вход и учётная запись»): their steps in order, what is typed kept on an
/// error, and nothing of a password left once the forms are closed.
@MainActor
final class SignInControllerTests: XCTestCase {
    private lazy var service = FakeSignIn()
    private lazy var forms = SignInController(service: service)

    private func open(_ form: SignInController.Form, mail: String = " anna@example.com ", password: String = "") {
        forms.open(form)
        forms.mail = mail
        forms.password = password
    }

    func testSigningInWithAPasswordClosesTheFormAndForgetsThePassword() async {
        open(.signIn, password: "Right-1")
        service.answers = [.password, .signedIn]
        await forms.go()
        XCTAssertEqual(service.asked, ["signIn anna@example.com", "password Right-1"], "the spaces around the mail go")
        XCTAssertNil(forms.form)
        XCTAssertEqual(forms.password, "")
        XCTAssertFalse(forms.busy)
    }

    func testAWrongPasswordKeepsWhatIsTyped() async {
        open(.signIn, password: "wrong")
        service.answers = [.password, .refused(.wrongPassword)]
        await forms.go()
        XCTAssertEqual(forms.form, .signIn)
        XCTAssertEqual(forms.problem, .wrongPassword)
        XCTAssertEqual(forms.password, "wrong")
        forms.password = "wrong1"
        XCTAssertNil(forms.problem, "typing again takes the error off")
    }

    /// Told once the forms are closed: the window goes and «Вы вошли» is said (PolkaAccountWindows).
    func testThePlayerIsToldToBeInOnlyOnce() async {
        var told = 0
        forms = SignInController(service: service, mail: "anna@example.com") { told += 1 }
        forms.open(.signIn)
        XCTAssertEqual(forms.mail, "anna@example.com", "the mail of a sign-in that expired is written already")
        forms.password = "wrong"
        service.answers = [.password, .refused(.wrongPassword), .password, .signedIn]
        await forms.go()
        XCTAssertEqual(told, 0)
        await forms.go()
        XCTAssertEqual(told, 1)
    }

    /// E-account-7: a touch outside closes only a window with nothing to lose.
    func testAWindowIsUntouchedUntilSomethingIsTyped() async {
        forms = SignInController(service: service, mail: "anna@example.com")
        forms.open(.signIn)
        XCTAssertTrue(forms.isUntouched, "a mail nobody typed is no loss")
        forms.password = "R"
        XCTAssertFalse(forms.isUntouched)
        forms.password = ""
        forms.mail = "a"
        XCTAssertFalse(forms.isUntouched)
        forms.mail = "anna@example.com"
        service.answers = [.code(sentTo: "a@b")]
        await forms.forgot()
        XCTAssertFalse(forms.isUntouched, "a code is on its way")
    }

    /// E-account-15, AC-12.
    func testWithoutAConnectionNothingIsAskedAndItsReturnTakesTheErrorOff() async {
        open(.signIn, password: "Right-1")
        service.answers = [.refused(.offline)]
        await forms.go()
        XCTAssertEqual(forms.problem, .offline)
        forms.connectionChanged(isOffline: true)
        XCTAssertEqual(forms.banner, .offline)
        await forms.go()
        XCTAssertEqual(service.asked.count, 1, "nothing is asked while there is no connection")
        forms.connectionChanged(isOffline: false)
        XCTAssertNil(forms.banner)
        XCTAssertEqual(forms.password, "Right-1")
        service.answers = [.password, .refused(.wrongPassword)]
        await forms.go()
        forms.connectionChanged(isOffline: false)
        XCTAssertEqual(forms.problem, .wrongPassword, "only what the connection was the cause of goes with its return")
        XCTAssertNil(forms.banner, "it stands under its field")
    }

    /// AC-09: «Войти с ней».
    func testAMailThatIsTakenIsCarriedToTheSignIn() async {
        open(.create, mail: "anna@example.com", password: "Strong-1")
        service.answers = [.refused(.accountExists)]
        await forms.go()
        XCTAssertEqual(forms.problem, .accountExists)
        forms.open(.signIn)
        XCTAssertEqual(forms.mail, "anna@example.com")
        XCTAssertNil(forms.problem)
    }

    func testAProviderNeedsNothingTypedAndClosesTheForm() async {
        open(.signIn, mail: "")
        service.answers = [.signedIn]
        await forms.signIn(with: .google)
        XCTAssertEqual(service.asked, ["page google"])
        XCTAssertNil(forms.form)
    }

    func testAProvidersPageClosedLeavesTheFormAsItWas() async {
        open(.create, password: "Right-1")
        service.answers = [.left]
        await forms.signIn(with: .apple)
        XCTAssertEqual(forms.form, .create)
        XCTAssertNil(forms.problem, "closing the page is no error")
        XCTAssertEqual(forms.password, "Right-1")
        XCTAssertFalse(forms.busy)
    }

    func testAProvidersPageThatFailsIsTold() async {
        open(.signIn)
        service.answers = [.refused(.providerFailed)]
        await forms.signIn(with: .microsoft)
        XCTAssertEqual(forms.form, .signIn)
        XCTAssertEqual(forms.problem, .providerFailed)
    }

    /// The page is left by MSAL's own error for it, and by no other. Its domain and codes as MSALError.h names them (the
    /// tests do not import MSAL).
    func testOnlyAPageThePlayerClosedCountsAsLeft() {
        XCTAssertTrue(Account.isLeft(NSError(domain: "MSALErrorDomain", code: -50005)))
        XCTAssertFalse(Account.isLeft(NSError(domain: "MSALErrorDomain", code: -50000)))
        XCTAssertFalse(Account.isLeft(NSError(domain: NSURLErrorDomain, code: -50005)))
        XCTAssertFalse(Account.isLeft(nil))
    }

    func testAnEmptyFieldIsToldWithoutAskingTheService() async {
        open(.signIn, mail: "  ")
        await forms.go()
        XCTAssertEqual(forms.problem, .mailMissing)
        await forms.forgot()
        XCTAssertEqual(forms.problem, .mailMissing)
        open(.create)
        await forms.go()
        XCTAssertEqual(forms.problem, .passwordMissing)
        XCTAssertEqual(service.asked, [])
    }

    /// E-account-5.
    func testAnAccountWithoutAPasswordGetsACode() async {
        open(.signIn)
        service.answers = [.code(sentTo: "a***@example.com"), .signedIn]
        await forms.go()
        XCTAssertEqual(forms.form, .signInCode)
        XCTAssertEqual(forms.sentTo, "a***@example.com")
        await forms.go()
        XCTAssertEqual(forms.problem, .codeMissing)
        forms.code = "123456"
        await forms.go()
        XCTAssertNil(forms.form)
        XCTAssertEqual(service.asked, ["signIn anna@example.com", "code 123456"])
    }

    func testAnEmptyPasswordIsToldOnceTheServiceAsksForOne() async {
        open(.signIn)
        service.answers = [.password]
        await forms.go()
        XCTAssertEqual(forms.problem, .passwordMissing)
        XCTAssertEqual(service.asked, ["signIn anna@example.com"])
    }

    /// E-account-6, for a new account and for a new password.
    func testARefusedNewPasswordDoesNotAskForTheCodeAgain() async {
        open(.create, password: "weak")
        service.answers = [.code(sentTo: ""), .password, .refused(.passwordRule), .signedIn]
        await forms.go()
        XCTAssertEqual(forms.form, .createCode)
        XCTAssertEqual(forms.sentTo, "anna@example.com", "the mail typed when the service names none")
        forms.code = "111111"
        await forms.go()
        XCTAssertEqual(forms.form, .create)
        XCTAssertEqual(forms.problem, .passwordRule)
        forms.password = "Strong-1"
        await forms.go()
        XCTAssertNil(forms.form)
        XCTAssertEqual(service.asked, ["create anna@example.com", "code 111111", "password weak", "password Strong-1"])
    }

    func testANewPasswordTakesTheCodeAndThePasswordTogether() async {
        open(.signIn, password: "forgotten")
        service.answers = [.code(sentTo: "a@b"), .refused(.wrongCode), .password, .refused(.passwordRule), .refused(.unavailable)]
        await forms.forgot()
        XCTAssertEqual(forms.form, .reset)
        XCTAssertEqual(forms.password, "", "the password forgotten is not the new one")
        forms.password = "weak"
        forms.code = "1"
        await forms.go()
        XCTAssertEqual(forms.problem, .wrongCode)
        XCTAssertNil(forms.codeTaken)
        forms.code = "2"
        await forms.go()
        XCTAssertEqual(forms.problem, .passwordRule)
        XCTAssertEqual(forms.codeTaken, "anna@example.com")
        await forms.go()
        XCTAssertEqual(service.asked.suffix(3), ["code 2", "password weak", "password weak"])
        XCTAssertNil(forms.codeTaken, "a flow the service lost asks for a code again")
        XCTAssertEqual(forms.problem, .newPasswordNotTaken, "a banned password comes with no reason told, so it is named")
        XCTAssertEqual(forms.code, "", "the code it took before is of no use")
        service.answers = [.code(sentTo: "a@b"), .signedIn]
        await forms.go()
        XCTAssertEqual(service.asked.last, "reset anna@example.com", "the next press sends a new code")
        XCTAssertTrue(forms.sentAgain)
        forms.code = "3"
        await forms.go()
        XCTAssertEqual(service.asked.last, "code 3")
        XCTAssertNil(forms.form)
    }

    func testAnotherMailAfterTheCodeBeginsANewAccountAgain() async {
        open(.create, password: "weak")
        service.answers = [.code(sentTo: ""), .password, .refused(.passwordRule), .code(sentTo: ""), .password, .signedIn]
        await forms.go()
        forms.code = "1"
        await forms.go()
        forms.mail = "other@example.com"
        await forms.go()
        XCTAssertEqual(service.asked.last, "create other@example.com")
        XCTAssertEqual(forms.form, .createCode)
        XCTAssertNil(forms.codeTaken, "the code of the other mail is still to be given")
        XCTAssertEqual(forms.code, "")
        forms.code = "2"
        await forms.go()
        XCTAssertEqual(service.asked.suffix(2), ["code 2", "password weak"])
        XCTAssertNil(forms.form)
    }

    func testAMailThatIsNoneIsToldWithoutAskingTheService() async {
        for mail in ["anna", "anna@example", "@example.com", "anna@", "an na@example.com", "a@b@example.com", "anna@example."] {
            open(.create, mail: mail, password: "Strong-1")
            await forms.go()
            XCTAssertEqual(forms.problem, .badMail, mail)
            open(.signIn, mail: mail, password: "Right-1")
            await forms.go()
            XCTAssertEqual(forms.problem, .badMail, mail)
            await forms.forgot()
            XCTAssertEqual(forms.problem, .badMail, mail)
        }
        XCTAssertEqual(service.asked, [])
    }

    /// A refusal with no reason told is said of what was given, with the way on (`SignInAnswer.unexplained`).
    func testARefusalWithNoReasonNamesTheCodeOrTheNewPassword() async {
        open(.create, password: "Password1")
        service.answers = [.code(sentTo: ""), .refused(.unavailable), .password, .refused(.unavailable), .code(sentTo: "")]
        await forms.go()
        forms.code = "1"
        await forms.go()
        XCTAssertEqual(forms.problem, .codeNotTaken)
        XCTAssertEqual(forms.form, .createCode, "«Отправить код ещё раз» is here")
        forms.code = "2"
        await forms.go()
        XCTAssertEqual(forms.problem, .newPasswordNotTaken)
        XCTAssertEqual(forms.form, .create, "where the password can be changed")
        forms.password = "Less-common-1"
        await forms.go()
        XCTAssertEqual(service.asked.last, "create anna@example.com", "a new code comes with the next press")
        XCTAssertEqual(forms.form, .createCode)
    }

    func testTheCodeIsSentAgainAndTheOldOneCleared() async {
        open(.create, password: "Strong-1")
        service.answers = [.code(sentTo: "a@b"), .code(sentTo: "a@b"), .refused(.offline)]
        await forms.go()
        forms.code = "1"
        await forms.sendAgain()
        XCTAssertTrue(forms.sentAgain)
        XCTAssertEqual(forms.code, "")
        XCTAssertEqual(forms.form, .createCode)
        await forms.sendAgain()
        XCTAssertEqual(forms.problem, .offline)
        XCTAssertFalse(forms.sentAgain)
        XCTAssertEqual(forms.password, "Strong-1", "the password of the new account still waits for its code")
    }

    /// E-account-8.
    func testAnAnswerAfterLeavingChangesNothing() async {
        open(.create, password: "Strong-1")
        service.answers = [.code(sentTo: "")]
        await forms.go()
        forms.code = "1"
        service.answers = [.password, .signedIn]
        service.meanwhile = { [forms] in forms.close() }
        await forms.go()
        XCTAssertNil(forms.form)
        XCTAssertNil(forms.problem)
        XCTAssertFalse(forms.busy)
        XCTAssertNil(forms.codeTaken)
        XCTAssertEqual(service.asked, ["create anna@example.com", "code 1"], "the password does not go after the player left")
    }

    /// E-account-8.
    func testThePasswordOfASignInLeftDoesNotGo() async {
        open(.signIn, password: "Right-1")
        service.answers = [.password, .signedIn]
        service.meanwhile = { [forms] in forms.back() }
        await forms.go()
        XCTAssertNil(forms.form)
        XCTAssertEqual(service.asked, ["signIn anna@example.com"])
    }

    func testBackGoesFromTheCodeToItsFormAndThenOut() async {
        open(.create, password: "Strong-1")
        service.answers = [.code(sentTo: "")]
        await forms.go()
        forms.back()
        XCTAssertEqual(forms.form, .create)
        forms.back()
        XCTAssertEqual(forms.form, .signIn)
        XCTAssertEqual(forms.mail, " anna@example.com ", "the mail stays")
        forms.back()
        XCTAssertNil(forms.form)
    }

    /// The tenant's setting not made, MSAL not set up: a refusal that blames nothing typed, never a crash.
    func testABuildWithoutSignInAnswersUnavailable() async {
        let answer = await NativeSignIn(account: Account(options: nil)).signIn("anna@example.com")
        XCTAssertEqual(answer, .refused(.unavailable))
    }

    func testAProblemIsAtItsField() {
        XCTAssertEqual(PolkaSignInForm.field(.wrongPassword), .password)
        XCTAssertEqual(PolkaSignInForm.field(.tooManyTries), .password)
        XCTAssertEqual(PolkaSignInForm.field(.accountExists), .mail)
        XCTAssertEqual(PolkaSignInForm.field(.wrongCode), .code)
        XCTAssertEqual(PolkaSignInForm.field(.codeNotTaken), .code)
        XCTAssertEqual(PolkaSignInForm.field(.newPasswordNotTaken), .password)
        XCTAssertNil(PolkaSignInForm.field(.offline))
        XCTAssertNil(PolkaSignInForm.field(.unavailable))
        XCTAssertNil(PolkaSignInForm.field(.notEnabled))
        XCTAssertEqual(PolkaSignInForm.field(.otherWay), .mail)
    }

    /// The keys made of a problem's name, which no test of literals sees.
    func testEveryProblemHasItsWords() {
        for language in ["ru", "en"] {
            let text = UIText(language: language)
            let framed = SignInProblem.allCases.filter { PolkaSignInForm.field($0) == nil }
            let keys = SignInProblem.allCases.map { "polkaSettings.problem." + $0.rawValue } + framed.map { "polkaSettings.problem.\($0.rawValue).title" }
            for key in keys {
                XCTAssertNotEqual(text[key], key, "\(language): \(key)")
            }
        }
    }
}
