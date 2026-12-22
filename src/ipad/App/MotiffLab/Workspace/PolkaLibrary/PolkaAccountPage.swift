import SwiftUI

/// What the account's page asks over the settings' sheet.
enum PolkaAccountAsking {
    /// «Имя и фото» (B-97) and «Удалить учётную запись…» (B-161).
    case profile, delete
}

/// «Учётная запись и тариф» of «Настройки» (brief 4.1.20, 4.1.21, 4.15.10; canvas B-97, B-156). Signed out: one action,
/// «Войти», and the line that says what it is for; the sign-in, a new account and a new password are on External ID's
/// page (`Account.signIn`, ADR 0014), the forms of B-157…B-159 waiting for its native sign-in to be on. Signed in: who, the
/// plan and what Pro has, the saving online (`LibrarySync`), signing out and deleting the account. Buying Pro has no
/// button until the App Store sells it: a control that would do nothing is not offered.
struct PolkaAccountPage: View {
    @EnvironmentObject private var account: Account
    @EnvironmentObject private var sync: LibrarySync
    @AppStorage(CloudSync.onKey) private var syncOn = true
    let library: LibraryModel
    let text: UIText
    let ask: (PolkaAccountAsking) -> Void
    @State private var getting = false
    /// Some of the pieces asked for did not come.
    @State private var notAllCame = false

    private var words: PolkaAccountWords { PolkaAccountWords(text: text) }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.lg) {
            if account.player == nil {
                PolkaCard { signedOut }
            } else {
                PolkaCard { identity }
                PolkaCard { plan }
                Text(text["polkaSettings.saving"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                    .accessibilityAddTraits(.isHeader)
                PolkaCard { saving }
                leaving
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // The plan and the profile a sleeping API has not given yet.
        .task { await account.refreshIfMissing() }
    }

    // MARK: - The sign-in

    private var signedOut: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaSettingsRow(title: text["polkaSettings.account.signedOut"], detail: text["polkaSettings.account.why"]) {
                signInButton
            }
            signInProblem
        }
    }

    private var signInButton: some View {
        Button(text["polkaSettings.account.signIn"]) { Task { await account.signIn() } }
            .buttonStyle(.polka(.main, place: .panel))
            .disabled(account.busy || !account.isAvailable)
    }

    @ViewBuilder private var signInProblem: some View {
        if let failure = account.signInFailure {
            PolkaProblemLine(line: [text["polkaSettings.account.failed"], failure.detail].compactMap { $0 }.joined(separator: " "))
        }
    }

    private var identity: some View {
        let who = words.identity(name: account.shownName, email: account.email)
        return VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            HStack(spacing: PolkaSpace.md) {
                PolkaProfilePhoto(photo: account.profile?.photo, name: account.shownName)
                PolkaSettingsRow(title: who.title, detail: account.signInExpired ? text["account.signInAgain"] : who.line) {
                    if account.signInExpired {
                        signInButton
                    } else {
                        Button(text["polkaSettings.profile"]) { ask(.profile) }
                            .buttonStyle(.polka(.normal, place: .panel))
                            // Unread, saving it would take off the name and photo kept online (E-account-4).
                            .polkaUnavailable(account.profile == nil ? text["polkaSettings.profile.unread"] : nil)
                    }
                }
            }
            signInProblem
        }
    }

    // MARK: - The plan

    private var plan: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaSettingsRow(title: words.plan(account.plan, failed: account.planFailed || account.signInExpired), detail: nil) {
                if account.plan == nil && account.planFailed {
                    Button(text["polkaSettings.plan.again"]) { Task { await account.refreshPlan() } }
                        .buttonStyle(.polka(.normal, place: .panel))
                }
            }
            Text(text["polkaSettings.plan.has"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.ink)
        }
    }

    // MARK: - Saving online

    private var saving: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaToggle(title: text["polkaSettings.saving.on"],
                        detail: words.saving(on: syncOn, syncing: sync.syncing, kept: sync.kept, overQuota: sync.overQuota,
                                             isPro: account.plan?.isPro == true),
                        isOn: $syncOn)
            PolkaRule()
            PolkaSettingsRow(title: text["polkaSettings.saving.nowTitle"], detail: text["polkaSettings.saving.nowLine"]) {
                Button(text["polkaSettings.saving.save"]) { Task { await sync.refresh(account, library, syncOn: syncOn) } }
                    .buttonStyle(.polka(.normal, place: .panel))
                    .polkaUnavailable(!syncOn ? text["polkaSettings.saving.off"] : sync.syncing ? text["polkaSettings.saving.now"] : nil)
            }
            if !sync.online.isEmpty {
                PolkaRule()
                PolkaSettingsRow(title: text["polkaSettings.away"], detail: text.count("polkaLibrary.pieces", sync.online.count)) {
                    Button(text["polkaSettings.away.get"], action: get)
                        .buttonStyle(.polka(.normal, place: .panel))
                        .disabled(getting)
                }
                if notAllCame { PolkaProblemLine(line: text["polkaSettings.away.failed"]) }
            }
        }
    }

    private func get() {
        getting = true
        notAllCame = false
        Task {
            await sync.getAllHere(account, library, syncOn: syncOn)
            notAllCame = !sync.online.isEmpty
            getting = false
        }
    }

    // MARK: - Leaving

    private var leaving: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            HStack(spacing: PolkaSpace.md) {
                Button(text["polkaSettings.account.signOut"], action: account.signOut)
                    .buttonStyle(.polka(.normal, place: .panel))
                Button(text["polkaSettings.delete.ask"]) { ask(.delete) }
                    .buttonStyle(.polka(.danger, place: .panel))
            }
            .disabled(account.busy)
            Text(text["polkaSettings.delete.note"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
        }
    }
}

/// A row of the settings: its title and line, and what it does at its end; under them at the accessibility sizes of text,
/// where the two do not fit beside each other.
struct PolkaSettingsRow<Action: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String
    let detail: String?
    @ViewBuilder let action: Action

    var body: some View {
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: PolkaSpace.sm))
            : AnyLayout(HStackLayout(spacing: PolkaSpace.md))
        row {
            PolkaTitleAndDetail(title: title, detail: detail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            action
        }
        .frame(minHeight: PolkaSize.control)
    }
}

/// What did not work, in `danger` with its sign (canvas B-157), said aloud as it comes.
struct PolkaProblemLine: View {
    let line: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            PolkaIcon(.info, size: PolkaMeasure.iconSmall)
            Text(line).polkaText(PolkaType.caption).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(PolkaColor.danger)
        .accessibilityElement(children: .combine)
        .onAppear { UIAccessibility.post(notification: .announcement, argument: line) }
    }
}
