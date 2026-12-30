import Foundation

/// The forms of signing in (canvas AC-04, AC-05, AC-15; kit rules, «Вход и учётная запись»): which one is open, what is typed, the
/// step under way and what went wrong. It asks the `SignInService` and never leaves a form on an error, so what is typed
/// stays. The passwords live here only while a form is open: they go once the player is in or leaves (`close`).
@MainActor
final class SignInController: ObservableObject {
    enum Form: Equatable, Sendable {
        /// AC-04.
        case signIn
        /// The code of an account made before passwords.
        case signInCode
        /// AC-05, then the code that confirms the mail.
        case create, createCode
        /// AC-15.
        case reset

        /// It asks for a new password, whose rule is told before it is sent.
        var asksNewPassword: Bool { self == .create || self == .reset }
    }

    /// The form open; nil while none is.
    @Published private(set) var form: Form?
    @Published var mail = "" { didSet { if mail != oldValue { edited() } } }
    @Published var password = "" { didSet { if password != oldValue { edited() } } }
    @Published var code = "" { didSet { if code != oldValue { edited() } } }
    @Published private(set) var busy = false
    @Published private(set) var problem: SignInProblem?
    /// This iPad has no connection now: nothing is asked until it is back, what is typed waits (AC-12).
    @Published private(set) var offline = false
    /// Where the code went, as the service shows it.
    @Published private(set) var sentTo = ""
    /// The code was sent once more («Код отправлен ещё раз»).
    @Published private(set) var sentAgain = false
    /// The mail whose code was taken: only the password is still to be given (E-account-6).
    @Published private(set) var codeTaken: String?

    private let service: SignInService
    /// The mail the forms were opened with, of a sign-in that expired (AC-23).
    private let given: String
    /// The player is in: told once the forms are closed.
    private let signedIn: () -> Void
    /// The service lost the flow after it took the code (it lasts ten minutes): the next try asks for a new code.
    private var flowLost = false
    /// Counts what the player asked for and the forms they left, so an answer that comes late changes nothing.
    private var asks = 0

    init(service: SignInService, mail: String = "", signedIn: @escaping () -> Void = {}) {
        self.service = service
        self.signedIn = signedIn
        given = mail
        self.mail = mail
    }

    /// Nothing would be lost if the window went: nothing is typed, asked or sent.
    var isUntouched: Bool { (form == .signIn || form == .create) && !busy && mail == given && password.isEmpty }

    private var typedMail: String { mail.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var typedCode: String { code.trimmingCharacters(in: .whitespacesAndNewlines) }

    // MARK: - Moving between the forms

    /// Opens a form, the mail kept; a password typed for another form does not come along.
    func open(_ form: Form) {
        reset()
        password = ""
        self.form = form
    }

    /// Back from a step to the form it began on (also «Другая почта»), or from «Вход» out of the forms.
    func back() {
        switch form {
        case .createCode: open(.create)
        case .signInCode, .create, .reset: open(.signIn)
        case .signIn, nil: close()
        }
    }

    /// Leaves the forms: nothing typed stays but the mail.
    func close() {
        reset()
        password = ""
        form = nil
    }

    private func reset() {
        asks += 1
        busy = false
        code = ""
        problem = nil
        sentAgain = false
        codeTaken = nil
        flowLost = false
    }

    /// The connection went or came back; what a try without it said goes with its return.
    func connectionChanged(isOffline: Bool) {
        offline = isOffline
        if !isOffline, problem == .offline { problem = nil }
    }

    /// A field changed: what was wrong with the last try is no longer said.
    private func edited() {
        problem = nil
        sentAgain = false
    }

    /// What is wrong with a mail before the service is asked; it answers one that is no mail with no reason told.
    private static func problem(ofMail mail: String) -> SignInProblem? {
        guard !mail.isEmpty else { return .mailMissing }
        let parts = mail.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, !mail.contains(where: \.isWhitespace) else { return .badMail }
        let domain = parts[1].split(separator: ".", omittingEmptySubsequences: false)
        return domain.count > 1 && !domain.contains(where: \.isEmpty) ? nil : .badMail
    }

    /// What the form open lacks before the service is asked, from its top field down.
    private var missing: SignInProblem? {
        switch form {
        case nil: return nil
        case .signIn: return Self.problem(ofMail: typedMail)
        case .create: if let wrong = Self.problem(ofMail: typedMail) { return wrong }
        case .signInCode, .createCode, .reset:
            // A flow the service lost begins with a new code, whatever the fields hold.
            if flowLost { return nil }
            if codeTaken == nil, typedCode.isEmpty { return .codeMissing }
            if form == .signInCode { return nil }
        }
        return password.isEmpty ? .passwordMissing : nil
    }

    // MARK: - The new password, checked here first (AC-26)

    /// The main button: a new password that breaks the rule is refused here and nothing is sent; the rest is the service's to say.
    func press() async {
        if missing == nil, passwordBreaksTheRule { problem = .passwordRule } else { await go() }
    }

    /// The player left the field of the password: what a new one lacks is said, unless another problem is. Not while a step is
    /// under way, which takes the field from the player.
    func passwordLeft() {
        if !busy, problem == nil, passwordBreaksTheRule { problem = .passwordRule }
    }

    private var passwordBreaksTheRule: Bool { form?.asksNewPassword == true && NewPasswordLack(password) != nil }

    // MARK: - The steps

    /// The step of the form open, as the service takes it: `press` checks a new password before it.
    func go() async {
        if let missing { problem = missing; return }
        switch form {
        case .signIn: await signIn()
        case .create: await create()
        case .signInCode, .createCode, .reset: await submitCode()
        case nil: return
        }
    }

    /// «Войти»: the mail, then the password when the account has one. An account made before passwords gets a code
    /// whatever was typed, so an empty password is told only when the service asks for it (E-account-5).
    private func signIn() async {
        let (mail, password) = (typedMail, self.password)
        let mine = asks + 1
        await step(codeOn: .signInCode) {
            let answer = await service.signIn(mail)
            // Left meanwhile: the password does not go (E-account-8).
            guard answer == .password, asks == mine else { return answer }
            return password.isEmpty ? .refused(.passwordMissing) : await service.submit(password: password)
        }
    }

    /// «Создать учётную запись»: the code to the mail first; a password the service refused after it is given again alone.
    private func create() async {
        let (mail, password) = (typedMail, self.password)
        let taken = codeTaken == mail
        let mine = asks + 1
        await step(codeOn: .createCode) {
            let answer = taken ? .password : await service.create(mail)
            guard answer == .password, asks == mine else { return answer }
            return await service.submit(password: password).unexplained(as: .newPasswordNotTaken)
        }
    }

    /// «Забыли пароль?»: the code goes to the mail typed at once (kit rules).
    func forgot() async {
        let mail = typedMail
        if let wrong = Self.problem(ofMail: mail) { problem = wrong; return }
        await step(codeOn: .reset) { await service.resetPassword(mail) }
        if form == .reset { password = "" }
    }

    /// The code, then the password typed beside it (AC-15) or before it (AC-05).
    private func submitCode() async {
        guard let form else { return }
        if flowLost { return await sendAgain() }
        let (mail, code, password, taken) = (typedMail, typedCode, self.password, codeTaken != nil)
        let mine = asks + 1
        await step(codeOn: form) {
            let answer = taken ? .password : await service.submit(code: code).unexplained(as: .codeNotTaken)
            // Left meanwhile: a new account is not finished behind the player's back (E-account-8).
            guard answer == .password, asks == mine else { return answer }
            codeTaken = mail
            let refused = form == .signInCode ? SignInProblem.unavailable : .newPasswordNotTaken
            return await service.submit(password: password).unexplained(as: refused)
        }
    }

    /// «Отправить код ещё раз»: the flow begun again, which works too when the first code or the flow is too old.
    func sendAgain() async {
        guard let form, !busy else { return }
        let mail = typedMail
        let mine = asks + 1
        await step(codeOn: form) {
            switch form {
            case .signIn, .signInCode: return await service.signIn(mail)
            case .create, .createCode: return await service.create(mail)
            case .reset: return await service.resetPassword(mail)
            }
        }
        guard asks == mine, problem == nil else { return }
        sentAgain = true
    }

    /// One ask at a time: its answer opens the form of the code or says what went wrong, unless the player left meanwhile.
    private func step(codeOn next: Form, _ ask: () async -> SignInAnswer) async {
        guard !busy, !offline else { return }
        asks += 1
        let mine = asks
        busy = true
        problem = nil
        sentAgain = false
        let answer = await ask()
        guard mine == asks else { return }
        busy = false
        switch answer {
        case .signedIn:
            close()
            signedIn()
        case .code(let sentTo):
            // This code is still to be given, whatever was typed or taken before it.
            code = ""
            codeTaken = nil
            flowLost = false
            self.sentTo = sentTo.isEmpty ? typedMail : sentTo
            form = next
        case .password:
            problem = .unavailable
        case .refused(let problem):
            // The password of a new account stands on the form before the code.
            if problem == .passwordRule || problem == .newPasswordNotTaken, form == .createCode { form = .create }
            if problem == .unavailable || problem == .newPasswordNotTaken, codeTaken != nil {
                codeTaken = nil
                code = ""
                flowLost = true
            }
            self.problem = problem
        }
    }
}
