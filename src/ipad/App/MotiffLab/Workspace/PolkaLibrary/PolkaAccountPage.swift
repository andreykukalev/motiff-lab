import SwiftUI

/// What the account's page asks over the settings' sheet.
enum PolkaAccountAsking {
    /// «Имя и фото» (B-97) and «Удалить учётную запись…» (B-161).
    case profile, delete
}

/// «Учётная запись и тариф» of «Настройки» (brief 4.1.20, 4.1.21, 4.15.10; canvas B-97, B-156). Signed out: one action,
/// «Войти», and the line that says what it is for; it opens the window of AC-04 over the settings
/// (`PolkaAccountWindows`). Signed in: who, the plan and what Pro has, the saving online (`LibrarySync`), signing out and deleting the account. Buying Pro has no
/// button until the App Store sells it: a control that would do nothing is not offered.
struct PolkaAccountPage: View {
    @EnvironmentObject private var account: Account
    @EnvironmentObject private var sync: LibrarySync
    @EnvironmentObject private var windows: PolkaAccountWindows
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
                plan.polkaPlate()
                Text(text["polkaSettings.saving"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                    .accessibilityAddTraits(.isHeader)
                saving.polkaRaised(cornerRadius: PolkaRadius.lg)
                leaving
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(PolkaAccountAsked(library: library))
    }

    // MARK: - The sign-in

    private var signedOut: some View {
        PolkaSettingsRow(title: text["polkaSettings.account.signedOut"], detail: text["polkaSettings.account.why"]) {
            signInButton
        }
    }

    private var signInButton: some View {
        Button(PolkaAccountStanding(account).title(text)) { windows.open(account) }
            .buttonStyle(.polka(.main, place: .panel))
            .disabled(account.busy || !account.isAvailable)
    }

    private var identity: some View {
        let who = words.identity(name: account.shownName, email: account.email)
        return HStack(spacing: PolkaSpace.md) {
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
    }

    // MARK: - The plan

    private var plan: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaSettingsRow(title: words.plan(account.plan, failed: account.planFailed, expired: account.signInExpired), detail: nil) {
                if account.plan == nil && account.planFailed {
                    Button(text["polkaSettings.plan.again"]) { Task { await account.refreshPlan() } }
                        .buttonStyle(.polka(.normal, place: .panel))
                }
            }
            Text(text["polkaSettings.plan.has"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.ink)
        }
    }

    // MARK: - Saving online

    /// Its rows on one white sheet, the rules between them from edge to edge (B-156).
    private var saving: some View {
        VStack(alignment: .leading, spacing: 0) {
            PolkaToggle(title: text["polkaSettings.saving.on"],
                        detail: words.saving(on: syncOn, syncing: sync.syncing, kept: sync.kept.shown(last: account.lastAnswers.pieces), overQuota: sync.overQuota,
                                             isPro: account.plan?.isPro == true),
                        isOn: $syncOn)
                .polkaSettingsCell()
            PolkaRule()
            PolkaSettingsRow(title: text["polkaSettings.saving.nowTitle"], detail: text["polkaSettings.saving.nowLine"]) {
                Button(text["polkaSettings.saving.save"]) { Task { await sync.refresh(account, library, syncOn: syncOn) } }
                    .buttonStyle(.polka(.normal, place: .panel))
                    .polkaUnavailable(!syncOn ? text["polkaSettings.saving.off"] : sync.syncing ? text["polkaSettings.saving.now"] : nil)
            }
            .polkaSettingsCell()
            if !sync.online.isEmpty {
                PolkaRule()
                PolkaSettingsRow(title: text["polkaSettings.away"], detail: text.count("polkaLibrary.pieces", sync.online.count)) {
                    Button(text["polkaSettings.away.get"], action: get)
                        .buttonStyle(.polka(.normal, place: .panel))
                        .disabled(getting)
                }
                .polkaSettingsCell()
            }
            if notAllCame { PolkaProblemLine(line: text["polkaSettings.away.failed"]).polkaSettingsCell() }
        }
    }

    private func get() {
        getting = true
        notAllCame = false
        Task {
            notAllCame = await !sync.getAllHere(account, library, syncOn: syncOn)
            getting = false
        }
    }

    // MARK: - Leaving

    private var leaving: some View {
        let note = Text(text["polkaSettings.delete.note"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.md) {
                leavingButtons
                note
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                leavingButtons
                note.fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var leavingButtons: some View {
        HStack(spacing: PolkaSpace.md) {
            Button(text["polkaSettings.account.signOut"], action: account.signOut)
                .buttonStyle(.polka(.normal, place: .panel))
            Button(text["polkaSettings.delete.ask"]) { ask(.delete) }
                .buttonStyle(.polka(.danger, place: .panel))
                .polkaUnavailable(account.signInExpired ? text["account.signInAgain"] : nil)
        }
        .disabled(account.busy)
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

extension View {
    /// The room round a row on a white sheet of rows, which `PolkaRule` divides from edge to edge (`polkaRaised`).
    func polkaSettingsCell() -> some View {
        padding(.horizontal, PolkaFormMeasure.inset).padding(.vertical, PolkaSpace.sm)
    }
}
