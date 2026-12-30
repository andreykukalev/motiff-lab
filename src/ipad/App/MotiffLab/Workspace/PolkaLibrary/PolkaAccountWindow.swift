import SwiftUI

/// Who is signed in (kit rules, «Учётная запись»; canvas AC-06), the small window the account's button opens then: the photo
/// or initials, the name, the mail and the way they sign in; the plan and the saving online, which both lead to
/// «Учётная запись и тариф» of «Настройки», the one place that changes them and deletes the account (B-161); and
/// «Выйти», which asks nothing: the pieces on the iPad stay.
struct PolkaAccountWindow: View {
    let library: LibraryModel
    let text: UIText
    @EnvironmentObject private var account: Account
    @EnvironmentObject private var sync: LibrarySync
    @EnvironmentObject private var windows: PolkaAccountWindows
    @AppStorage(CloudSync.onKey) private var syncOn = true

    private var words: PolkaAccountWords { PolkaAccountWords(text: text) }

    var body: some View {
        PolkaDialogCard(width: PolkaSize.signinWindow, close: windows.closeWindow) {
            VStack(spacing: 0) {
                PolkaWindowStepHeader(title: text["polkaSettings.account.noName"], back: nil,
                                      close: PolkaAction(title: text["polkaLibrary.close"], perform: windows.closeWindow))
                ViewThatFits(in: .vertical) {
                    content.polkaCatches()
                    ScrollView { content }
                }
            }
        }
        .modifier(PolkaAccountAsked(library: library))
        // Asking for them may be what finds the sign-in expired: the window is then the sign-in's (AC-23).
        .onChange(of: account.signInExpired) { _, expired in if expired { windows.open(account) } }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xl) {
            identity
            rows
            Button {
                windows.closeWindow()
                account.signOut()
            } label: {
                Text(text["polkaSettings.account.signOut"]).frame(maxWidth: .infinity)
            }
            .buttonStyle(.polka(.normal))
            .disabled(account.busy)
        }
        .padding(.horizontal, PolkaSpace.xxxl)
        .padding(.top, PolkaSpace.lg)
        .padding(.bottom, PolkaSpace.xxxl)
    }

    private var identity: some View {
        let standing = PolkaAccountStanding(account)
        return HStack(spacing: PolkaSpace.lg) {
            PolkaProfilePhoto(photo: account.profile?.photo, name: standing.name, size: PolkaSigninMeasure.accountPhoto)
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                Text(standing.title(text)).polkaText(PolkaType.titlePage).foregroundStyle(PolkaColor.ink)
                if let email = account.email, email != standing.name {
                    Text(email).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                }
                // The one way there is until Apple, Google and Microsoft are set up in the tenant (infra/README.md).
                Label { Text(text["polkaAccount.way.mail"]).polkaText(PolkaType.caption) } icon: { PolkaIcon(.mail, size: PolkaMeasure.iconSmall) }
                    .foregroundStyle(PolkaColor.text2)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var rows: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        return VStack(spacing: 0) {
            row(text["polkaAccount.plan"], words.planName(account.plan, failed: account.planFailed))
            PolkaRule()
            row(text["polkaSettings.saving"], words.saved(on: syncOn, kept: sync.kept.shown(last: account.lastAnswers.pieces), isPro: account.plan?.isPro == true))
        }
        .clipShape(shape)
        .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth).allowsHitTesting(false) }
    }

    /// A row that leads to the account's part of the settings.
    private func row(_ title: String, _ value: String) -> some View {
        Button { windows.openSettings() } label: {
            HStack(spacing: PolkaSpace.sm) {
                Text(title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).frame(maxWidth: .infinity, alignment: .leading)
                Text(value).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted).multilineTextAlignment(.trailing)
                PolkaIcon(.right, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
            }
            .padding(.leading, PolkaSpace.lg)
            .padding(.trailing, PolkaSpace.md)
            .frame(minHeight: PolkaSigninMeasure.accountRow)
        }
        .buttonStyle(PolkaPressStyle())
    }
}

/// The header of a small window of the account that is one step (canvas AC-06, AC-15): the way back where there is one, the
/// title and the close.
struct PolkaWindowStepHeader: View {
    let title: String
    let back: PolkaAction?
    let close: PolkaAction

    var body: some View {
        HStack(spacing: PolkaSpace.xs) {
            if let back {
                Button(action: back.perform) {
                    PolkaIcon(.left, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
                .accessibilityLabel(back.title)
                .help(back.title)
            }
            Text(title).polkaText(PolkaType.titlePanel.sized(PolkaSigninMeasure.stepTitle)).foregroundStyle(PolkaColor.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            PolkaCloseButton(title: close.title, close: close.perform)
        }
        .padding(.leading, back == nil ? PolkaSpace.xxxl : PolkaSpace.md)
        .padding(.trailing, PolkaSpace.md)
        .padding(.top, PolkaSpace.md)
    }
}

/// Asks for what a sleeping API has not given of the account yet, as long as this shows (`LibrarySync.askUntilAnswered`), and
/// anew for another sign-in.
struct PolkaAccountAsked: ViewModifier {
    @EnvironmentObject private var account: Account
    @EnvironmentObject private var sync: LibrarySync
    @AppStorage(CloudSync.onKey) private var syncOn = true
    let library: LibraryModel

    func body(content: Content) -> some View {
        content.task(id: [account.accountId, String(account.signInExpired), String(syncOn)]) {
            await sync.askUntilAnswered(account, library, syncOn: syncOn)
        }
    }
}
