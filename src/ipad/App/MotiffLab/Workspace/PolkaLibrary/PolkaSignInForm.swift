import SwiftUI

/// The fields of the form open in the sign-in's window (canvas AC-04, AC-05, AC-15): what went wrong with the service in a frame
/// over them (AC-11, AC-12), with a field under it (AC-08, AC-09). What is typed stays.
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
            guard asksCode, let refused = problem.flatMap({ Self.place(of: $0, among: fields) }) else { return }
            focus = refused == .password && shown ? .passwordShown : refused
        }
    }

    // MARK: - What the form asks

    private var asksCode: Bool { form == .signInCode || form == .createCode || form == .reset }
    private var asksPassword: Bool { form != .signInCode && form != .createCode }
    /// A new password, whose rule is told before it is sent.
    private var newPassword: Bool { form == .create || form == .reset }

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

    /// What went wrong, said at `field`.
    private func problem(at field: Field) -> SignInProblem? {
        forms.problem.flatMap { Self.place(of: $0, among: fields) == field ? $0 : nil }
    }

    /// It under its field, in the room of the longest line of the form, which waits under the last field while nothing is said: the
    /// buttons under the fields stay where they are (instruction of 29 December, part 4; E-account-20).
    @ViewBuilder private func line(under field: Field) -> some View {
        let roomed = forms.problem.flatMap { Self.place(of: $0, among: fields) } ?? fields.last
        if field == roomed {
            ZStack(alignment: .topLeading) {
                PolkaProblemLine(line: text["polkaSettings.problem." + longest.rawValue], silent: true)
                    .frame(minHeight: PolkaSize.touchMin)
                    .hidden()
                if let wrong = problem(at: field) { said(wrong) }
            }
        }
    }

    /// The problem of the form with the most words.
    private var longest: SignInProblem { newPassword ? .newPasswordNotTaken : asksCode ? .wrongCode : .noAccount }

    /// Its words, with the way on where the mail has an account already (AC-09).
    private func said(_ problem: SignInProblem) -> some View {
        HStack(spacing: PolkaSpace.xs) {
            PolkaProblemLine(line: text["polkaSettings.problem." + problem.rawValue])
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
        let typing = focus == .password || focus == .passwordShown
        return VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaLabelledField(label: label, focused: typing, refused: problem(at: .password) != nil, opensEmpty: true,
                               height: PolkaSize.signinField) {
                HStack(spacing: 0) {
                    Group {
                        if shown {
                            TextField("", text: $forms.password).focused($focus, equals: .passwordShown)
                        } else {
                            SecureField("", text: $forms.password).focused($focus, equals: .password)
                        }
                    }
                    .textContentType(newPassword ? .newPassword : .password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit { Task { await forms.go() } }
                    .accessibilityLabel(label)
                    .accessibilityIdentifier("ml-signin-password")
                    eye(typing: typing)
                }
            }
            if newPassword {
                Text(text["polkaSettings.form.rule"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            line(under: .password)
        }
        .disabled(forms.busy)
    }

    /// Shows the password or hides it again; the field typed in stays so.
    private func eye(typing: Bool) -> some View {
        let name = text[shown ? "polkaSettings.form.hidePassword" : "polkaSettings.form.showPassword"]
        return Button {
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
                        .onSubmit { if form == .reset { focus = shown ? .passwordShown : .password } else { Task { await forms.go() } } }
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
            Button { Task { await forms.go() } } label: {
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

/// What went wrong with the service or the connection, in a frame over the fields (canvas AC-11, AC-12): it is not about what is
/// typed. Said aloud as it comes.
private struct PolkaSignInBanner: View {
    let problem: SignInProblem
    let text: UIText

    var body: some View {
        let (title, line) = (text["polkaSettings.problem.\(problem.rawValue).title"], text["polkaSettings.problem." + problem.rawValue])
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
    /// What stands in the frame over the fields: no connection while there is none, or what is about no field.
    var banner: SignInProblem? {
        offline ? .offline : problem.flatMap { PolkaSignInForm.field($0) == nil ? $0 : nil }
    }
}
