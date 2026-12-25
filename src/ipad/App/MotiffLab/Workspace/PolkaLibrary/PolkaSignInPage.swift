import SwiftUI

/// The form open in the settings, in the page's place: its name, «Назад» (from the code to its form, from «Вход» back to the
/// page) and the form. `done` once none is open: the player is in, or left.
struct PolkaSignInPage: View {
    @ObservedObject var forms: SignInController
    let wide: Bool
    let text: UIText
    let close: () -> Void
    let done: () -> Void

    var body: some View {
        PolkaSettingsPage(title: forms.form.map { text[PolkaSignInForm.title($0)] } ?? "", wide: wide, text: text, close: close) {
            Button(action: forms.back) {
                PolkaIcon(.left, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityLabel(text["polkaSettings.back"])
            .help(text["polkaSettings.back"])
        } content: {
            if let form = forms.form { PolkaSignInForm(form: form, forms: forms, text: text).id(form) }
        }
        .onChange(of: forms.form) { _, form in if form == nil { done() } }
    }
}

/// The forms of signing in (canvas B-157 «Вход», B-158 «Новая учётная запись», B-159 «Новый пароль»), and the code from the mail
/// that confirms a new account or signs in an old one, laid out as B-159's. An error stands over the main button and
/// frames the fields it is about, and what is typed stays (kit rules, «Настройки»).
struct PolkaSignInForm: View {
    enum Field: Hashable { case mail, password, passwordShown, code }

    let form: SignInController.Form
    @ObservedObject var forms: SignInController
    let text: UIText
    @FocusState private var focus: Field?
    /// The password as typed, shown by the eye.
    @State private var shown = false

    static func title(_ form: SignInController.Form) -> String {
        switch form {
        case .signIn, .signInCode: "polkaSettings.form.signIn"
        case .create, .createCode: "polkaSettings.form.create"
        case .reset: "polkaSettings.form.reset"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.lg) {
            if asksCode { code } else { mail }
            if asksPassword { password }
            if let problem = forms.problem { PolkaProblemLine(line: text["polkaSettings.problem." + problem.rawValue]).id(problem) }
            Button { Task { await forms.go() } } label: {
                Text(text[forms.busy ? "polkaSettings.form.busy" : action]).frame(maxWidth: .infinity)
            }
            .buttonStyle(.polka(.main))
            .disabled(forms.busy)
            others
        }
        .frame(maxWidth: PolkaMeasure.formWidth, alignment: .leading)
        .onAppear { focus = forms.problem.flatMap(Self.field) ?? first }
        .onChange(of: forms.problem) { _, problem in
            guard let problem else { return }
            if let field = Self.field(problem) { focus = field == .password && shown ? .passwordShown : field }
        }
    }

    // MARK: - What the form asks

    private var asksCode: Bool { form == .signInCode || form == .createCode || form == .reset }
    private var asksPassword: Bool { form == .signIn || form == .create || form == .reset }
    /// A new password, whose rule is told before it is sent.
    private var newPassword: Bool { form == .create || form == .reset }

    /// Where typing begins.
    private var first: Field {
        guard asksCode else { return .mail }
        return forms.codeTaken == nil ? .code : .password
    }

    /// The field a problem is about; nil when it is about none.
    static func field(_ problem: SignInProblem) -> Field? {
        switch problem {
        case .mailMissing, .badMail, .noAccount, .accountExists, .otherWay: .mail
        case .passwordMissing, .wrongPassword, .passwordRule, .newPasswordNotTaken: .password
        case .codeMissing, .wrongCode, .codeNotTaken: .code
        case .offline, .notEnabled, .providerFailed, .unavailable: nil
        }
    }

    private var action: String {
        switch form {
        case .signIn, .signInCode: "polkaSettings.account.signIn"
        case .create, .createCode: "polkaSettings.form.create.do"
        case .reset: "polkaSettings.form.reset.do"
        }
    }

    // MARK: - The fields

    private var mail: some View {
        // A mail and a password that do not fit are framed both: which one is wrong is not known.
        let refused = forms.problem.map { Self.field($0) == .mail || $0 == .wrongPassword } ?? false
        return PolkaFormField(label: text["polkaSettings.form.mail"], focused: focus == .mail, refused: refused) {
            TextField("", text: $forms.mail)
                .focused($focus, equals: .mail)
                .textContentType(.username)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .onSubmit { focus = shown ? .passwordShown : .password }
                .accessibilityLabel(text["polkaSettings.form.mail"])
        }
        .disabled(forms.busy)
    }

    private var password: some View {
        let label = text[form == .reset ? "polkaSettings.form.newPassword" : "polkaSettings.form.password"]
        let typing = focus == .password || focus == .passwordShown
        return VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaFormField(label: label, focused: typing, refused: forms.problem.map { Self.field($0) == .password } ?? false) {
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
                    eye(typing: typing)
                }
            }
            if newPassword {
                Text(text["polkaSettings.form.rule"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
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
            Text(text["polkaSettings.form.oldAccount"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
        }
        // The code taken already: only the password is asked for again (E-account-6).
        if forms.codeTaken == nil {
            Text(text.format(forms.sentAgain ? "polkaSettings.form.sentAgain" : "polkaSettings.form.sentTo", forms.sentTo))
                .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
            PolkaFormField(label: text["polkaSettings.form.code"], focused: focus == .code,
                           refused: forms.problem.map { Self.field($0) == .code } ?? false) {
                TextField("", text: $forms.code)
                    .focused($focus, equals: .code)
                    .textContentType(.oneTimeCode)
                    .keyboardType(.numberPad)
                    .submitLabel(asksPassword ? .next : .go)
                    .onSubmit { if asksPassword { focus = shown ? .passwordShown : .password } else { Task { await forms.go() } } }
                    .accessibilityLabel(text["polkaSettings.form.code"])
            }
            .disabled(forms.busy)
        }
    }

    // MARK: - The other ways

    private var others: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch form {
            case .signIn:
                Button(text["polkaSettings.form.forgot"]) { Task { await forms.forgot() } }
                Button(text["polkaSettings.form.toCreate"]) { forms.open(.create) }
            case .create:
                Button(text["polkaSettings.form.toSignIn"]) { forms.open(.signIn) }
            case .signInCode, .createCode, .reset:
                Button(text["polkaSettings.form.again"]) { Task { await forms.sendAgain() } }
                Button(text["polkaSettings.form.otherMail"], action: forms.back)
            }
        }
        .buttonStyle(.polka(.text))
        .disabled(forms.busy)
        .polkaTextButtonAtColumnStart()
    }
}

/// A field of a form (canvas B-157): its name over it, 50 high, framed `danger` when what it holds was refused.
struct PolkaFormField<Field: View>: View {
    let label: String
    let focused: Bool
    var refused = false
    @ViewBuilder let field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            Text(label).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.ink).accessibilityHidden(true)
            field
                .polkaText(PolkaType.body)
                .foregroundStyle(PolkaColor.ink)
                .padding(.leading, PolkaSpace.md)
                .frame(minHeight: PolkaMeasure.formField)
                .polkaField(focused: focused, refused: refused)
        }
        .frame(maxWidth: PolkaMeasure.formWidth, alignment: .leading)
    }
}
