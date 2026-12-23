import SwiftUI

/// Deleting the account, step by step (canvas B-161; kit rules, «Удалить учётную запись»): first what is saved online is
/// read, so nothing goes that was not named; the pieces that are not on this iPad may be got here; then everything goes.
/// The steps themselves are the kept layer's (`LibrarySync`, `Account.deleteOnlineData`), given by the dialog.
@MainActor
final class PolkaAccountDeletion: ObservableObject {
    enum Step: Equatable {
        /// What is online is being read; it could not be, and then nothing is deleted.
        case reading, unread
        /// Known and shown: the only step the deleting starts from.
        case asking
        /// The pieces not here are being got; everything online is going.
        case getting, deleting
    }

    /// What did not work, said in the dialog, which stays.
    enum Problem: Equatable { case notAllCame, notDeleted, readOnly }

    struct Steps {
        /// How many pieces are online, how many of them are not on this iPad, and how many that are here may have
        /// changes of another device online (E-account-9); nil when that cannot be read (E-account-1).
        let read: @MainActor () async -> (kept: Int, missing: Int, edited: Int)?
        let getMissing: @MainActor () async -> Void
        let delete: @MainActor () async -> Account.OnlineDeletion
    }

    @Published private(set) var step = Step.reading
    /// The pieces that would be lost whole, and the others online, which are here too.
    @Published private(set) var missing = 0
    @Published private(set) var others = 0
    /// Of those, the ones that may have changes of another device which are not here.
    @Published private(set) var edited = 0
    @Published private(set) var problem: Problem?
    private let steps: Steps

    init(_ steps: Steps) {
        self.steps = steps
    }

    func read() async {
        step = .reading
        guard let online = await steps.read() else {
            step = .unread
            return
        }
        missing = online.missing
        others = max(online.kept - online.missing, 0)
        edited = online.edited
        step = .asking
    }

    /// «Скачать их»; the pieces that did not come are still named (E-account-2).
    func getMissing() async {
        guard step == .asking, missing > 0 else { return }
        problem = nil
        step = .getting
        await steps.getMissing()
        await read()
        if step == .asking && missing > 0 { problem = .notAllCame }
    }

    /// Everything online goes; true once it has, and the player is signed out. A deleting that was not confirmed may have
    /// erased a part, so what is online is read again before it is asked again (E-account-3).
    func delete() async -> Bool {
        guard step == .asking else { return false }
        problem = nil
        step = .deleting
        let outcome = await steps.delete()
        if outcome == .done || outcome == .signedOut { return true }
        guard outcome == .failed else {
            problem = outcome == .readOnly ? .readOnly : .notDeleted
            step = .asking
            return false
        }
        problem = .notDeleted
        await read()
        return false
    }
}

/// What the account's page asks, over the settings' sheet.
struct PolkaAccountAskingDialog: View {
    @EnvironmentObject private var account: Account
    @EnvironmentObject private var sync: LibrarySync
    @AppStorage(CloudSync.onKey) private var syncOn = true
    let asking: PolkaAccountAsking
    let library: LibraryModel
    let text: UIText
    let close: () -> Void

    var body: some View {
        switch asking {
        case .profile: PolkaProfileDialog(account: account, text: text, close: close)
        case .delete: PolkaAccountDeletionDialog(steps: steps, isPro: account.plan?.isPro == true, text: text, close: close)
        }
    }

    private var steps: PolkaAccountDeletion.Steps {
        let account = account
        let sync = sync
        let library = library
        let syncOn = syncOn
        return PolkaAccountDeletion.Steps(
            read: {
                // A pass first, so what another device changed is here before it goes online.
                await sync.refresh(account, library, syncOn: syncOn)
                guard case .pieces(let kept, _) = sync.kept, let edited = await sync.editedElsewhere(account, library) else { return nil }
                return (kept: kept, missing: sync.online.count, edited: edited)
            },
            getMissing: { _ = await sync.getAllHere(account, library, syncOn: syncOn) },
            delete: { await account.deleteOnlineData() })
    }
}

/// «Удалить учётную запись?» (canvas B-161): first the pieces that would be lost whole, with «Скачать их», then what goes for
/// good and what stays, with Pro that the App Store's subscription is not cancelled by it, and that the sign-in's email and
/// password stay, which the app cannot delete yet (`Account.deleteOnlineData`).
struct PolkaAccountDeletionDialog: View {
    @EnvironmentObject private var sync: LibrarySync
    @StateObject private var deletion: PolkaAccountDeletion
    let isPro: Bool
    let text: UIText
    let close: () -> Void

    init(steps: PolkaAccountDeletion.Steps, isPro: Bool, text: UIText, close: @escaping () -> Void) {
        _deletion = StateObject(wrappedValue: PolkaAccountDeletion(steps))
        self.isPro = isPro
        self.text = text
        self.close = close
    }

    var body: some View {
        PolkaDialog(title: text["polkaSettings.delete.title"], width: PolkaMeasure.dialogNarrowWidth, close: leave) {
            PolkaCloseButton(title: text["polkaLibrary.close"], close: leave)
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                switch deletion.step {
                case .reading: line(text["polkaSettings.delete.reading"])
                case .unread:
                    if let problem = deletion.problem { PolkaProblemLine(line: said(problem)) }
                    line(text[sync.kept == .signInExpired ? "account.signInAgain" : "polkaSettings.delete.unread"])
                    Button(text["polkaSettings.plan.again"]) { Task { await deletion.read() } }
                        .buttonStyle(.polka(.normal, place: .panel))
                case .asking, .getting, .deleting: consequences
                }
            }
        } footer: {
            PolkaDialogButtons {
                Button(text["polkaLibrary.cancel"], action: leave).buttonStyle(.polka(.normal))
                    .disabled(deletion.step == .deleting)
                Button(text["polkaSettings.delete.action"]) { Task { if await deletion.delete() { close() } } }
                    .buttonStyle(.polka(.danger))
                    // A pass under way could still send a piece after everything went.
                    .disabled(deletion.step != .asking || sync.syncing)
            }
        }
        .task { await deletion.read() }
    }

    /// Everything going cannot be stopped half way, so the dialog stays until it is known how it went (E-account-3).
    private func leave() {
        if deletion.step != .deleting { close() }
    }

    @ViewBuilder private var consequences: some View {
        let words = PolkaAccountWords(text: text)
        if deletion.missing > 0 { missing }
        if let problem = deletion.problem { PolkaProblemLine(line: said(problem)) }
        list("polkaSettings.delete.goes", words.erased(others: deletion.others, missing: deletion.missing, edited: deletion.edited))
        list("polkaSettings.delete.stays", [text["polkaSettings.delete.here"]])
        line(text["polkaSettings.delete.signInStays"])
        if isPro { line(text["polkaSettings.delete.subscription"]) }
    }

    private var missing: some View {
        PolkaSettingsRow(title: text.count("polkaSettings.delete.missing", deletion.missing), detail: nil) {
            Button(text["polkaSettings.delete.getThem"]) { Task { await deletion.getMissing() } }
                .buttonStyle(.polka(.normal, place: .panel))
                .disabled(deletion.step != .asking)
        }
        .padding(PolkaSpace.md)
        .overlay {
            RoundedRectangle(cornerRadius: PolkaRadius.lg).strokeBorder(PolkaColor.danger, lineWidth: PolkaMeasure.controlBorderWidth)
        }
    }

    private func list(_ title: String, _ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(text[title]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).accessibilityAddTraits(.isHeader)
            ForEach(lines, id: \.self) { one in line("• " + one).accessibilityLabel(one) }
        }
    }

    private func line(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink).fixedSize(horizontal: false, vertical: true)
    }

    private func said(_ problem: PolkaAccountDeletion.Problem) -> String {
        switch problem {
        case .notAllCame: text["polkaSettings.away.failed"]
        case .notDeleted: text["polkaSettings.delete.failed"]
        case .readOnly: text["polkaSettings.readOnly"]
        }
    }
}
