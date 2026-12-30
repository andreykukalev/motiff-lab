import XCTest
@testable import MotiffLab

/// The account's button and its windows (kit rules, «Вход и учётная запись»; canvas AC-01…AC-23): what the button says of the
/// account, which window it opens and what stays after, how the sign-in's windows lie in the room there is.
@MainActor
final class PolkaAccountWindowsTests: XCTestCase {
    private let russian = UIText(language: "ru")
    private let english = UIText(language: "en")

    // MARK: - The button

    func testTheButtonSaysHowTheAccountStands() {
        let nobody = PolkaAccountStanding(name: nil, email: nil, expired: false)
        XCTAssertEqual(nobody.title(russian), "Войти")
        XCTAssertEqual(nobody.spoken(russian), "Войти в учётную запись")

        let irina = PolkaAccountStanding(name: "Ирина Смирнова", email: "irina@example.com", expired: false)
        XCTAssertEqual(irina.title(russian), "Ирина Смирнова")
        XCTAssertEqual(irina.spoken(russian), "Учётная запись: Ирина Смирнова, вход выполнен")
        XCTAssertEqual(irina.spoken(english), "Account: Ирина Смирнова, signed in")

        let expired = PolkaAccountStanding(name: "Ирина Смирнова", email: "irina@example.com", expired: true)
        XCTAssertEqual(expired.title(russian), "Войти снова")
        XCTAssertEqual(expired.spoken(russian), "Учётная запись: Ирина Смирнова, вход истёк, войти снова")
    }

    func testAnAccountWithoutANameIsCalledByItsMail() {
        XCTAssertEqual(PolkaAccountStanding(name: "", email: "irina@example.com", expired: false).title(russian), "irina@example.com")
        let unknown = PolkaAccountStanding(name: "", email: nil, expired: false)
        XCTAssertEqual(unknown.title(russian), "Учётная запись", "signed in, never «Войти»")
        XCTAssertEqual(unknown.spoken(russian), "Учётная запись, вход выполнен")
    }

    // MARK: - The windows

    func testSigningInClosesTheWindowAndLeavesWhatIsUnderIt() async {
        let service = FakeSignIn()
        let windows = PolkaAccountWindows { _ in service }
        let account = Account(options: nil)
        windows.openSettings()
        windows.open(account)
        XCTAssertEqual(windows.settings, .account, "«Войти» of the settings opens its window over them")
        guard case .signIn(let forms)? = windows.window else { return XCTFail("nobody is signed in: the sign-in's window") }
        XCTAssertEqual(forms.form, .signIn)
        forms.mail = "anna@example.com"
        forms.password = "Right-1"
        service.answers = [.password, .signedIn]
        await forms.go()
        XCTAssertNil(windows.window)
        XCTAssertEqual(windows.settings, .account)
        XCTAssertNotNil(windows.welcome)
        XCTAssertEqual(PolkaAccountWindows.Welcome(name: "Ирина Смирнова").words(russian), "Вы вошли: Ирина Смирнова")
        XCTAssertEqual(PolkaAccountWindows.Welcome(name: "").words(russian), "Вы вошли")
    }

    func testTheSettingsOpenOnThePartAskedFor() {
        let windows = PolkaAccountWindows { _ in FakeSignIn() }
        windows.openSettings(on: .ai)
        XCTAssertEqual(windows.settings, .ai, "«Открыть настройки» of a question with no key")
        XCTAssertTrue(windows.isOpen)
        windows.closeSettings()
        XCTAssertFalse(windows.isOpen)
        windows.openSettings()
        XCTAssertEqual(windows.settings, .account)
    }

    func testTheButtonOpensWhoIsSignedInOnlyWhileTheSignInHolds() {
        XCTAssertTrue(PolkaAccountStanding(name: "Ирина Смирнова", email: nil, expired: false).isSignedIn)
        XCTAssertTrue(PolkaAccountStanding(name: "", email: nil, expired: false).isSignedIn)
        XCTAssertFalse(PolkaAccountStanding(name: "Ирина Смирнова", email: nil, expired: true).isSignedIn, "AC-23: the sign-in")
        XCTAssertFalse(PolkaAccountStanding(name: nil, email: nil, expired: false).isSignedIn)
    }

    func testTheWindowClosedForgetsWhatWasTypedAndTellsNothing() {
        let windows = PolkaAccountWindows { _ in FakeSignIn() }
        windows.open(Account(options: nil))
        guard case .signIn(let forms)? = windows.window else { return XCTFail("the sign-in's window") }
        forms.password = "Right-1"
        windows.closeWindow()
        XCTAssertFalse(windows.isOpen)
        XCTAssertEqual(forms.password, "")
        XCTAssertNil(windows.welcome)
    }

    // MARK: - The account's window

    func testTheAccountsWindowSaysThePlanAndTheSavingShortly() {
        let words = PolkaAccountWords(text: russian)
        let pro = AccountPlan(plan: .pro, isTester: false, chosen: nil, features: [])
        let free = AccountPlan(plan: .free, isTester: false, chosen: nil, features: [])
        XCTAssertEqual(words.planName(pro, failed: false), "Pro")
        XCTAssertEqual(words.planName(free, failed: false), "Бесплатный")
        XCTAssertEqual(words.planName(nil, failed: false), "Проверяем…")
        XCTAssertEqual(words.planName(nil, failed: true), "Нет ответа", "never guessed")
        let kept = LibrarySync.Kept.pieces(214, listed: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(words.saved(on: true, kept: kept, isPro: false), "214 из 300")
        XCTAssertEqual(words.saved(on: true, kept: kept, isPro: true), "214")
        XCTAssertEqual(words.saved(on: false, kept: kept, isPro: true), "Выключено")
        XCTAssertEqual(words.saved(on: true, kept: .unreachable, isPro: true), "Нет ответа")
    }

    // MARK: - The room

    private func shape(_ form: SignInController.Form, _ width: CGFloat, _ height: CGFloat, largeText: Bool = false) -> PolkaSignInShape {
        PolkaSignInShape(form, in: CGSize(width: width, height: height), least: PolkaSigninMeasure.roomLeast, largeText: largeText)
    }

    func testTheNewAccountLooksAnotherWayThanTheSignIn() {
        XCTAssertEqual(shape(.signIn, 1194, 790).width, PolkaSize.signinWindow)
        let landscape = shape(.create, 1194, 790)
        XCTAssertEqual(landscape.width, PolkaSize.signupWindowLandscape)
        XCTAssertEqual(landscape.other, .beside, "AC-05")
        let upright = shape(.create, 834, 1150)
        XCTAssertEqual(upright.width, PolkaSize.signupWindowPortrait)
        XCTAssertEqual(upright.other, .beside, "AC-18")
        let half = shape(.create, 590, 790)
        XCTAssertEqual(half.width, PolkaSize.signupWindowHalf)
        XCTAssertEqual(half.other, .foot, "AC-20")
        XCTAssertEqual(shape(.create, 1194, 790, largeText: true).other, .foot, "the largest text needs the width")
        XCTAssertEqual(shape(.signIn, 1194, 790).other, .foot, "AC-04")
    }

    func testARefusalIsSaidUnderAFieldTheFormShows() {
        typealias Form = PolkaSignInForm
        XCTAssertEqual(Form.place(of: .wrongPassword, among: [.mail, .password]), .password)
        XCTAssertEqual(Form.place(of: .mailMissing, among: [.mail, .password]), .mail)
        XCTAssertEqual(Form.place(of: .wrongCode, among: [.code]), .code)
        XCTAssertEqual(Form.place(of: .tooManyTries, among: [.code]), .code, "a new code refused: the form has no password")
        XCTAssertEqual(Form.place(of: .accountExists, among: [.code]), .code)
        XCTAssertNil(Form.place(of: .offline, among: [.mail, .password]), "a frame over the fields is not a field's")
    }

    func testOverAKeyboardOnlyTheFieldsAndTheMainButtonStay() {
        for form in [SignInController.Form.signIn, .create] {
            let over = shape(form, 1194, 400)
            XCTAssertTrue(over.tight, "AC-16")
            XCTAssertEqual(over.other, .afterFields, "a low room may have no keyboard: the way to the other window stays")
            XCTAssertFalse(shape(form, 834, 1150).tight)
        }
    }
}
