import SwiftUI

/// The fields of the form open in the sign-in's window (canvas AC-04, AC-05, AC-15): what went wrong with the service in a frame
/// over them (AC-11, AC-12, AC-27), with a field under it (AC-08, AC-09, AC-26). What is typed stays.
struct PolkaSignInForm: View {
    enum Field: Hashable { case mail, password, passwordShown, code }

    let form: SignInController.Form
    @ObservedObject var forms: SignInController
    let text: UIText
    @FocusState private var focus: Field?
    /// The password as typed, shown by the eye.
    @State private var shown = false

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.lg) {
            if let banner = forms.banner { PolkaSignInBanner(problem: banner, text: text).id(banner) }
            if asksCode { code } else { mail }
            if asksPassword { password }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // The keyboard comes by itself only for the code just sent: over the first forms it would cover what they offer.
        .onAppear { if asksCode { focus = forms.codeTaken == nil ? .code : .password } }
        // The fields lose it while a step is under way: there the refused one is typed in again at once.
        .onChange(of: forms.problem) { _, problem in
            // What the iPad itself refuses was no step: the field may just have been left, and is not taken back to.
            guard asksCode, lack == nil, let refused = problem.flatMap({ Self.place(of: $0, among: fields) }) else { return }
            focus = refused == .password && shown ? .passwordShown : refused
        }
        .onChange(of: typesPassword) { _, typing in
            // Asked once the focus has settled: the eye hands it from one field of the password to the other.
            if !typing { Task { if !typesPassword { forms.passwordLeft() } } }
        }
    }

    // MARK: - What the form asks

    private var asksCode: Bool { form == .signInCode || form == .createCode || form == .reset }
    private var asksPassword: Bool { form != .signInCode && form != .createCode }
    private var typesPassword: Bool { focus == .password || focus == .passwordShown }
    /// What the rule still asks of the new password that was refused (AC-26); nil when only the service knows why.
    private var lack: NewPasswordLack? { forms.problem == .passwordRule ? NewPasswordLack(forms.password) : nil }

    /// The field a problem is about; nil when it is about none, and stands over them all.
    static func field(_ problem: SignInProblem) -> Field? {
        switch problem {
        case .mailMissing, .badMail, .noAccount, .accountExists: .mail
        case .passwordMissing, .wrongPassword, .tooManyTries, .passwordRule, .newPasswordNotTaken: .password
        case .codeMissing, .wrongCode, .codeNotTaken: .code
        case .offline, .notEnabled, .unavailable: nil
        }
    }

    /// The fields the form shows, from the top.
    private var fields: [Field] {
        let first: [Field] = !asksCode ? [.mail] : forms.codeTaken == nil ? [.code] : []
        return first + (asksPassword ? [.password] : [])
    }

    /// The field a problem is said under: its own, or the last where the form does not show that one (a new code refused for too
    /// many tries); nil for a problem about none.
    static func place(of problem: SignInProblem, among fields: [Field]) -> Field? {
        field(problem).flatMap { fields.contains($0) ? $0 : fields.last }
    }

    /// Whether it stands in the frame over the fields of `form`: what is about none of them, and the sign-in closed for a while after
    /// too many wrong passwords, which another password does not open (AC-27).
    static func isFramed(_ problem: SignInProblem, on form: SignInController.Form?) -> Bool {
        field(problem) == nil || problem == .tooManyTries && form == .signIn
    }

    /// The field what went wrong is said under now; nil when nothing did or it stands in the frame.
    private var refused: Field? {
        forms.problem.flatMap { Self.isFramed($0, on: form) ? nil : Self.place(of: $0, among: fields) }
    }

    /// What went wrong, said at `field`.
    private func problem(at field: Field) -> SignInProblem? { refused == field ? forms.problem : nil }

    /// It under its field, in the room of the longest line of the form, which waits under the last field while nothing is said: the
    /// buttons under the fields stay where they are (instruction of 29 December, part 4; E-account-20).
    @ViewBuilder private func line(under field: Field) -> some View {
        if field == refused ?? fields.last {
            ZStack(alignment: .topLeading) {
                PolkaProblemLine(line: text["polkaSettings.problem." + longest.rawValue], silent: true)
                    .frame(minHeight: PolkaSize.touchMin)
                    .hidden()
                if let wrong = problem(at: field) { said(wrong) }
            }
        }
    }

    /// The problem of the form with the most words.
    private var longest: SignInProblem { form.asksNewPassword ? .newPasswordNotTaken : asksCode ? .wrongCode : .noAccount }

    /// Its words, with the way on where the mail has an account already (AC-09).
    private func said(_ problem: SignInProblem) -> some View {
        HStack(spacing: PolkaSpace.xs) {
            PolkaProblemLine(line: lack?.words(text) ?? text["polkaSettings.problem." + problem.rawValue])
            if problem == .accountExists {
                Button { forms.open(.signIn) } label: {
                    Text(text["polkaAccount.signInWithIt"]).polkaText(PolkaType.labelSm).underline().foregroundStyle(PolkaColor.danger)
                        .frame(minHeight: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaPressStyle())
                .fixedSize()
            }
        }
        .id(problem)
    }

    // MARK: - The fields

    private var mail: some View {
        // A mail and a password that do not fit are framed both: which one is wrong is not known.
        let refused = problem(at: .mail) != nil || forms.problem == .wrongPassword
        return VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaLabelledField(label: text["polkaSettings.form.mail"], focused: focus == .mail, refused: refused, opensEmpty: true,
                               height: PolkaSize.signinField) {
                TextField("", text: $forms.mail)
                    .focused($focus, equals: .mail)
                    .textContentType(.username)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    .onSubmit { focus = shown ? .passwordShown : .password }
                    .accessibilityLabel(text["polkaSettings.form.mail"])
                    .accessibilityIdentifier("ml-signin-mail")
            }
            line(under: .mail)
        }
        .disabled(forms.busy)
    }

    private var password: some View {
        let label = text[form == .reset ? "polkaSettings.form.newPassword" : form == .create ? "polkaAccount.choosePassword" : "polkaSettings.form.password"]
        return VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaLabelledField(label: label, focused: typesPassword, refused: problem(at: .password) != nil, opensEmpty: true,
                               height: PolkaSize.signinField) {
                HStack(spacing: 0) {
                    Group {
                        if shown {
                            TextField("", text: $forms.password).focused($focus, equals: .passwordShown)
                        } else {
                            SecureField("", text: $forms.password).focused($focus, equals: .password)
                        }
                    }
                    .textContentType(form.asksNewPassword ? .newPassword : .password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit { Task { await forms.press() } }
                    .accessibilityLabel(label)
                    .accessibilityIdentifier("ml-signin-password")
                    eye
                }
            }
            if form.asksNewPassword {
                Text(text["polkaSettings.form.rule"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            line(under: .password)
        }
        .disabled(forms.busy)
    }

    /// Shows the password or hides it again; the field typed in stays so.
    private var eye: some View {
        let name = text[shown ? "polkaSettings.form.hidePassword" : "polkaSettings.form.showPassword"]
        return Button {
            let typing = typesPassword
            shown.toggle()
            if typing { focus = shown ? .passwordShown : .password }
        } label: {
            PolkaIcon(shown ? .eyeoff : .eye, size: PolkaMeasure.iconMedium)
                .foregroundStyle(PolkaColor.textMuted)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
        .accessibilityLabel(name)
        .help(name)
    }

    @ViewBuilder private var code: some View {
        if form == .signInCode {
            Text(text["polkaSettings.form.oldAccount"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.text2)
                .fixedSize(horizontal: false, vertical: true)
        }
        // The code taken already: only the password is asked for again (E-account-6).
        if forms.codeTaken == nil {
            Text(sent).polkaText(PolkaType.body).foregroundStyle(PolkaColor.text2)
                .fixedSize(horizontal: false, vertical: true)
            // The window that asks the code alone is named by it already (AC-24).
            let label = text[form == .reset ? "polkaSettings.form.code" : "polkaSettings.form.code.short"]
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaLabelledField(label: label, focused: focus == .code, refused: problem(at: .code) != nil, opensEmpty: true,
                                   height: PolkaSize.signinField) {
                    TextField("", text: $forms.code)
                        .focused($focus, equals: .code)
                        .textContentType(.oneTimeCode)
                        .keyboardType(.numberPad)
                        .submitLabel(form == .reset ? .next : .go)
                        .onSubmit { if form == .reset { focus = shown ? .passwordShown : .password } else { Task { await forms.press() } } }
                        .accessibilityLabel(text["polkaSettings.form.code"])
                }
                line(under: .code)
            }
            .disabled(forms.busy)
        }
    }

    /// Where the code went, the address in a stronger weight (AC-15, AC-24).
    private var sent: AttributedString {
        let key = "polkaSettings.form.\(forms.sentAgain ? "sentAgain" : "sentTo")" + (form == .createCode ? ".create" : "")
        var words = AttributedString(text.format(key, forms.sentTo))
        if let address = words.range(of: forms.sentTo) { words[address].font = PolkaType.body.strong.font }
        return words
    }
}

/// The main button of the form open, and under it the other ways of a code (AC-15); «Забыли пароль?» stands over it (AC-04).
/// Without a connection they wait for it (AC-12).
struct PolkaSignInActions: View {
    let form: SignInController.Form
    @ObservedObject var forms: SignInController
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            if form == .signIn {
                Button(text["polkaSettings.form.forgot"]) { Task { await forms.forgot() } }
                    .buttonStyle(.polka(.text, place: .panel))
                    .polkaTextButtonAtColumnStart()
            }
            Button { Task { await forms.press() } } label: {
                Text(text[forms.busy ? "polkaSettings.form.busy" : action]).frame(maxWidth: .infinity)
            }
            .buttonStyle(.polka(.main, place: .signIn))
            .accessibilityIdentifier("ml-signin-go")
            if form != .signIn && form != .create {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 0) {
                        again
                        Spacer(minLength: 0)
                        otherMail.padding(.trailing, -PolkaSpace.lg)
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        again
                        otherMail
                    }
                }
                .buttonStyle(.polka(.text, place: .panel))
                .polkaTextButtonAtColumnStart()
            }
        }
        .polkaUnavailable(forms.offline ? text["polkaSettings.problem.offline"] : nil)
        .disabled(forms.busy)
    }

    private var again: some View { Button(text["polkaSettings.form.again"]) { Task { await forms.sendAgain() } } }
    private var otherMail: some View { Button(text["polkaSettings.form.otherMail"], action: forms.back) }

    private var action: String {
        switch form {
        case .signIn, .signInCode: "polkaSettings.account.signIn"
        case .create, .createCode: "polkaSettings.form.create.do"
        case .reset: "polkaSettings.form.reset.do"
        }
    }
}

/// What went wrong with the service or the connection, or too many tries, in a frame over the fields (canvas AC-11, AC-12, AC-27):
/// typing something else does not help. Said aloud as it comes.
private struct PolkaSignInBanner: View {
    let problem: SignInProblem
    let text: UIText

    var body: some View {
        let key = "polkaSettings.problem." + problem.rawValue
        // The same is said under a field too, where there is no title over it.
        let (title, line) = (text[key + ".title"], text[problem == .tooManyTries ? key + ".framed" : key])
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        HStack(alignment: .top, spacing: PolkaSpace.sm) {
            PolkaIcon(problem == .offline ? .wifioff : .info, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.danger)
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                Text(line).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.text2)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(PolkaSpace.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay { shape.strokeBorder(PolkaColor.danger, lineWidth: PolkaSize.lineWidth) }
        .accessibilityElement(children: .combine)
        .onAppear { UIAccessibility.post(notification: .announcement, argument: title + ". " + line) }
    }
}

extension SignInController {
    /// What stands in the frame over the fields: no connection while there is none, or what `isFramed`.
    var banner: SignInProblem? {
        offline ? .offline : problem.flatMap { PolkaSignInForm.isFramed($0, on: form) ? $0 : nil }
    }
}

extension NewPasswordLack {
    /// Only what is missing, all of it (canvas AC-26): the characters, then the kinds.
    @MainActor func words(_ text: UIText) -> String {
        if isNotLatin { return text["polkaSettings.lack.latin"] }
        let named = absent.map { text["polkaSettings.lack.kind." + $0.rawValue] }
        return [
            characters > 0 ? text.count("polkaSettings.lack.characters", characters) : nil,
            kinds > 0 ? text.format("polkaSettings.lack.kinds.\(kinds == 1 ? "one" : "two")", named) : nil,
        ].compactMap { $0 }.joined(separator: " ")
    }
}
