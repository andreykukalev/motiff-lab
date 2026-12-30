import XCTest
@testable import MotiffLab

/// A new password checked on the iPad before it is sent (canvas AC-26), and the frame of too many tries (AC-27).
@MainActor
final class NewPasswordLackTests: XCTestCase {
    private let russian = UIText(language: "ru")
    private let english = UIText(language: "en")
    private lazy var service = FakeSignIn()
    private lazy var forms = SignInController(service: service)

    private func open(_ form: SignInController.Form, mail: String = "anna@example.com", password: String = "") {
        forms.open(form)
        forms.mail = mail
        forms.password = password
    }

    private func said(_ password: String, _ text: UIText? = nil) -> String? {
        NewPasswordLack(password)?.words(text ?? russian)
    }

    // MARK: - The rule

    func testAPasswordThatKeepsTheRuleLacksNothing() {
        for password in ["Strong-1", "strong-1", "Strong12", "STRONG 1", "Aa1~`\"\\<>", String(repeating: "aB1", count: 80)] {
            XCTAssertNil(NewPasswordLack(password), password)
        }
        XCTAssertNil(NewPasswordLack(""), "nothing typed is missing, not wrong")
    }

    func testOnlyWhatIsMissingIsNamed() {
        XCTAssertEqual(said("password1"), "Не хватает ещё одного вида: добавьте заглавную букву или символ.", "AC-26")
        XCTAssertEqual(said("PASSWORD-"), "Не хватает ещё одного вида: добавьте строчную букву или цифру.")
        XCTAssertEqual(said("Pass-1"), "Нужно ещё 2 знака.")
        XCTAssertEqual(said("Strong1"), "Нужен ещё 1 знак.")
        XCTAssertEqual(said("aB1"), "Нужно ещё 5 знаков.")
        XCTAssertEqual(said("password"), "Добавьте ещё два вида из трёх: заглавную букву, цифру, символ.")
        XCTAssertEqual(said("123"), "Нужно ещё 5 знаков. Добавьте ещё два вида из трёх: строчную букву, заглавную букву, символ.",
                       "E-account-23: both, so that the second is no surprise")
        XCTAssertEqual(said("pass1", english), "3 more characters are needed. One more kind is missing: add an upper-case letter or a symbol.")
    }

    func testAPasswordNotInLatinSaysOnlyThat() {
        for password in ["Пароль-1", "Strong-1я", "п", "Strong-1é", "Strong-1№"] {
            XCTAssertEqual(said(password), "Пароль принимает только латиницу. Переключите раскладку.", password)
        }
    }

    /// The names of the kinds and the plural forms are made of values, which no test of literals sees.
    func testEveryLackHasItsWords() {
        for text in [russian, english] {
            for password in ["a", "aB", "aB1", "aaaaaa", "Strong1", "PASSWORD", "12345678", "--------", "ж"] {
                let words = said(password, text) ?? ""
                XCTAssertFalse(words.isEmpty || words.contains("polkaSettings") || words.contains("{"), words)
            }
        }
    }

    // MARK: - Before it is sent

    func testANewPasswordThatBreaksTheRuleIsNotSent() async {
        open(.create, password: "weak")
        await forms.press()
        XCTAssertEqual(forms.problem, .passwordRule)
        XCTAssertEqual(forms.form, .create)
        XCTAssertEqual(forms.password, "weak", "what is typed stays")
        XCTAssertEqual(service.asked, [])

        service.answers = [.code(sentTo: "a@b"), .password, .refused(.passwordRule)]
        forms.password = "Password-1"
        await forms.press()
        XCTAssertEqual(service.asked, ["create anna@example.com"])
        forms.code = "1"
        await forms.press()
        XCTAssertEqual(service.asked.last, "password Password-1")
        XCTAssertEqual(forms.problem, .passwordRule, "the service's own check decides")
        XCTAssertNil(NewPasswordLack(forms.password), "its refusal has the words of its own")
    }

    func testANewPasswordForAnAccountIsCheckedBeforeItsCodeGoes() async {
        open(.signIn)
        service.answers = [.code(sentTo: "a@b"), .password, .signedIn]
        await forms.forgot()
        forms.password = "weak"
        await forms.press()
        XCTAssertEqual(forms.problem, .codeMissing, "from the top field down")
        forms.code = "1"
        await forms.press()
        XCTAssertEqual(forms.problem, .passwordRule)
        XCTAssertEqual(service.asked, ["reset anna@example.com"], "the code is not spent on a password that will be refused")
        forms.password = "Strong-1"
        await forms.press()
        XCTAssertEqual(service.asked.suffix(2), ["code 1", "password Strong-1"])
        XCTAssertNil(forms.form)
    }

    /// The rule is a new password's: an old one may be older than it.
    func testThePasswordOfASignInIsNotChecked() async {
        open(.signIn, password: "старый")
        forms.passwordLeft()
        XCTAssertNil(forms.problem)
        service.answers = [.password, .signedIn]
        await forms.press()
        XCTAssertEqual(service.asked, ["signIn anna@example.com", "password старый"])
    }

    func testLeavingTheFieldSaysWhatIsMissing() async {
        open(.create)
        forms.passwordLeft()
        XCTAssertNil(forms.problem, "nothing typed yet is no mistake")
        forms.password = "weak"
        XCTAssertNil(forms.problem, "nothing is said while it is typed")
        forms.passwordLeft()
        XCTAssertEqual(forms.problem, .passwordRule)
        forms.password = "weaker"
        XCTAssertNil(forms.problem)
        forms.mail = "anna"
        await forms.press()
        XCTAssertEqual(forms.problem, .badMail)
        forms.passwordLeft()
        XCTAssertEqual(forms.problem, .badMail, "another problem is not talked over")
    }

    /// The fields are off while a step is under way, so the focus goes by itself.
    func testAStepUnderWayIsNotLeavingTheField() async {
        open(.signIn)
        service.answers = [.code(sentTo: "a@b"), .code(sentTo: "a@b")]
        await forms.forgot()
        forms.password = "weak"
        service.meanwhile = { [forms] in forms.passwordLeft() }
        await forms.sendAgain()
        XCTAssertNil(forms.problem)
        XCTAssertTrue(forms.sentAgain, "«Новый код отправлен» is said")
    }

    // MARK: - Too many tries

    func testTooManyTriesStandInTheFrameAndTheSignInStaysOpen() async {
        open(.signIn, password: "wrong")
        service.answers = [.password, .refused(.tooManyTries), .password, .signedIn]
        await forms.press()
        XCTAssertEqual(forms.banner, .tooManyTries, "AC-27")
        XCTAssertFalse(forms.busy)
        XCTAssertEqual(forms.password, "wrong")
        await forms.press()
        XCTAssertNil(forms.form, "«Войти» can be pressed again at once")
    }

    /// Where a code is asked for, the way in by the password is not what is closed.
    func testTooManyTriesWithACodeStandUnderTheField() async {
        open(.signIn)
        service.answers = [.code(sentTo: "a@b"), .refused(.tooManyTries)]
        await forms.forgot()
        await forms.sendAgain()
        XCTAssertEqual(forms.problem, .tooManyTries)
        XCTAssertNil(forms.banner)
    }

    /// The words are the same for every mail: they never say that there is an account, nor name the mail.
    func testTheFrameTellsNothingOfTheAccount() {
        let key = "polkaSettings.problem.tooManyTries"
        XCTAssertEqual(russian[key + ".title"], "Слишком много попыток")
        XCTAssertEqual(russian[key + ".framed"], "Вход по паролю закрыт на время. Попробуйте через несколько минут.")
        XCTAssertEqual(english[key + ".title"], "Too many tries")
        XCTAssertEqual(english[key + ".framed"], "Signing in with a password is closed for a while. Try again in a few minutes.")
    }
}
