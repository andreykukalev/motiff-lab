import SwiftUI

/// The small window of signing in, in the middle over the screen it was opened from (kit rules, «Вход и учётная запись»): the
/// sign-in (canvas AC-04), the new account, which looks another way (AC-05: the warm half beside its form; AC-18 upright, AC-20
/// in half a screen, over it), and the code from the mail, alone or with a new password (AC-15). What is typed stays on an
/// error; the fields scroll, and the main button stands under them in view.
struct PolkaSignInWindow: View {
    @ObservedObject var forms: SignInController
    let text: UIText
    let close: () -> Void
    /// The room for the window: the screen without the keyboard.
    @State private var room = CGSize.zero
    /// The fields' own height as last laid out; nil before that.
    @State private var fieldsHeight: CGFloat?
    /// The room a whole window needs, more with larger text.
    @ScaledMetric(relativeTo: .body) private var least = PolkaSigninMeasure.roomLeast
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ZStack {
            if let form = forms.form { window(form) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { room = $0 }
        .task { await Connection.follow(forms.connectionChanged) }
    }

    private func window(_ form: SignInController.Form) -> some View {
        let shape = PolkaSignInShape(form, in: room, least: least, largeText: typeSize.isAccessibilitySize)
        // A touch outside does not take away what is typed (E-account-7).
        return PolkaDialogCard(width: shape.width, close: { if forms.isUntouched { close() } }) {
            HStack(alignment: .top, spacing: 0) {
                if shape.other == .beside {
                    PolkaNewAccountSide(text: text) { forms.open(.signIn) }
                        .disabled(forms.busy)
                        .frame(width: PolkaSize.signupWindowSide)
                }
                column(form, shape)
            }
            // The two halves are as high as the higher of them.
            .fixedSize(horizontal: false, vertical: shape.other == .beside)
            .id(form)
        }
        // The card stays while its form changes, so that VoiceOver, sent to the new title, still goes back to the button that
        // opened the window (E-form-9).
        .onChange(of: form) { UIAccessibility.post(notification: .screenChanged, argument: nil) }
    }

    private func column(_ form: SignInController.Form, _ shape: PolkaSignInShape) -> some View {
        VStack(spacing: 0) {
            // Over the fields, which would take the touches of the way back's lower edge.
            header(form, shape).zIndex(1)
            // As high as its fields, scrolling only when the room is lower: the same view either way, as in PolkaDialog, so a
            // field typed in keeps the keyboard.
            ScrollView {
                VStack(spacing: 0) {
                    PolkaSignInForm(form: form, forms: forms, text: text)
                        .padding(.horizontal, PolkaSpace.xxxl)
                        .padding(.top, PolkaSpace.lg)
                        .padding(.bottom, PolkaSpace.sm)
                    if shape.other == .afterFields { foot(form) }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fieldsHeight = $0 }
            }
            .frame(maxHeight: fieldsHeight)
            .scrollBounceBehavior(.basedOnSize)
            PolkaSignInActions(form: form, forms: forms, text: text)
                .padding(.horizontal, PolkaSpace.xxxl)
                .padding(.bottom, PolkaSpace.xxl)
            if shape.other == .foot { foot(form) }
        }
    }

    // MARK: - The header

    @ViewBuilder private func header(_ form: SignInController.Form, _ shape: PolkaSignInShape) -> some View {
        let closing = PolkaAction(title: text["polkaLibrary.close"], perform: close)
        switch form {
        case .signInCode, .createCode, .reset:
            let from = title(form == .createCode ? .create : .signIn)
            PolkaWindowStepHeader(title: title(form),
                                  back: PolkaPanelBack(title: from, spoken: text.format("polkaPiece.panelBack.spoken", from), perform: forms.back),
                                  close: closing)
        case .signIn, .create:
            if shape.tight {
                PolkaWindowStepHeader(title: title(form), back: nil, close: closing).padding(.bottom, PolkaSpace.sm)
                    .overlay(alignment: .bottom) { PolkaRule() }
            } else if shape.other == .beside {
                PolkaCloseButton(title: closing.title, close: close)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding([.top, .trailing], PolkaSpace.md)
            } else {
                opening(form)
            }
        }
    }

    /// The title and what the account is for, under it; over a new account's form on the warm ground (AC-20).
    private func opening(_ form: SignInController.Form) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaWindowTitle(title: title(form)).padding(.trailing, PolkaSize.touchMin)
            // What went wrong with the service stands in its place (AC-11, AC-12).
            if form == .create || forms.banner == nil {
                Text(form == .create ? text.format("polkaAccount.gives", String(CloudSync.freeProjectsOnline)) : text["polkaAccount.gives.short"])
                    .polkaText(PolkaType.body).foregroundStyle(PolkaColor.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PolkaSpace.xxxl)
        .padding(.top, PolkaSpace.xxl)
        .padding(.bottom, form == .create ? PolkaSpace.xl : 0)
        .background(form == .create ? PolkaColor.track : Color.clear)
        .overlay(alignment: .bottom) { if form == .create { PolkaRule() } }
        .overlay(alignment: .topTrailing) {
            PolkaCloseButton(title: text["polkaLibrary.close"], close: close).padding([.top, .trailing], PolkaSpace.md)
        }
    }

    private func title(_ form: SignInController.Form) -> String {
        switch form {
        case .signIn: text["polkaSettings.form.signIn"]
        case .create: text["polkaSettings.form.create"]
        case .signInCode, .createCode: text["polkaSettings.form.code"]
        case .reset: text["polkaSettings.form.reset"]
        }
    }

    // MARK: - The other window

    /// «Впервые здесь?» on the window's plate under the sign-in (AC-04), «Уже есть учётная запись?» under a new account's form
    /// where the warm half does not hold it (AC-20); scrolled to after the fields of a tight window.
    @ViewBuilder private func foot(_ form: SignInController.Form) -> some View {
        if form == .signIn {
            other("polkaAccount.firstTime", "polkaSettings.form.toCreate", .create)
                .padding(.vertical, PolkaSpace.md)
                .background(PolkaColor.track)
        } else if form == .create {
            other("polkaAccount.haveOne", "polkaSettings.account.signIn", .signIn).padding(.bottom, PolkaSpace.xl)
        }
    }

    private func other(_ question: String, _ action: String, _ form: SignInController.Form) -> some View {
        let words = Text(text[question]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.text2)
        let button = Button(text[action]) { forms.open(form) }.buttonStyle(.polka(.normal)).disabled(forms.busy)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.md) {
                words
                Spacer(minLength: 0)
                button
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                words
                button
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, PolkaSpace.xxxl)
    }
}

/// How the window of a form lies in the room it has (kit rules, «Окно входа», «Окно новой записи», «Клавиатура»).
struct PolkaSignInShape: Equatable {
    /// Where the way to the other window stands: always somewhere, as a low room may have no keyboard to put away.
    enum OtherWay: Equatable {
        /// In the warm half beside the new account's form.
        case beside
        /// Under the main button.
        case foot
        /// After the fields, which scroll.
        case afterFields
    }

    let width: CGFloat
    let other: OtherWay
    /// The room, over a keyboard or in a low window, does not take the whole window (AC-16): the title in one line, the
    /// fields and the main button.
    let tight: Bool

    /// `least` is the height the whole window needs.
    init(_ form: SignInController.Form, in room: CGSize, least: CGFloat, largeText: Bool) {
        tight = room.height < least
        let free = room.width - 2 * PolkaSpace.xl
        let beside = form == .create && !tight && !largeText && free >= PolkaSize.signupWindowSide + PolkaSize.signinWindow
        other = beside ? .beside : tight ? .afterFields : .foot
        if beside {
            width = free >= PolkaSize.signupWindowLandscape ? PolkaSize.signupWindowLandscape : PolkaSize.signupWindowPortrait
        } else {
            width = form == .create ? PolkaSize.signupWindowHalf : PolkaSize.signinWindow
        }
    }
}

/// The title of the sign-in's and the new account's windows (canvas AC-04, AC-05).
struct PolkaWindowTitle: View {
    let title: String

    var body: some View {
        Text(title).polkaText(PolkaType.display.sized(PolkaSigninMeasure.title)).foregroundStyle(PolkaColor.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The warm half of the new account's window (canvas AC-05, AC-18): what the account gives, and the way to sign in instead.
struct PolkaNewAccountSide: View {
    let text: UIText
    let signIn: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xl) {
            PolkaWindowTitle(title: text["polkaSettings.form.create"])
            VStack(alignment: .leading, spacing: PolkaSpace.lg) {
                gives(.cloud, "polkaAccount.gives.pieces", text.format("polkaAccount.gives.pieces.line", String(CloudSync.freeProjectsOnline)))
                gives(.ask, "polkaAccount.gives.assistant", text["polkaAccount.gives.pro"])
                gives(.note, "polkaAccount.gives.recognition", text["polkaAccount.gives.pro"])
            }
            Text(text["polkaAccount.without"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                Text(text["polkaAccount.haveOne"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.text2)
                Button(action: signIn) { Text(text["polkaSettings.account.signIn"]).frame(maxWidth: .infinity) }
                    .buttonStyle(.polka(.normal))
            }
        }
        .padding(PolkaSpace.xxxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(PolkaColor.track)
        .overlay(alignment: .trailing) { PolkaColor.line.frame(width: PolkaSize.lineWidth) }
    }

    private func gives(_ icon: PolkaIconName, _ title: String, _ line: String) -> some View {
        HStack(alignment: .top, spacing: PolkaSpace.md) {
            PolkaIcon(icon, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
                .frame(width: PolkaSigninMeasure.sideTile, height: PolkaSigninMeasure.sideTile)
                .background(PolkaColor.raised, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
            PolkaTitleAndDetail(title: text[title], detail: line)
        }
        .accessibilityElement(children: .combine)
    }
}
