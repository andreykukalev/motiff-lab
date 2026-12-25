import Foundation

/// «Учётная запись и тариф» in words (canvas B-97, B-156, B-161): who is signed in, the plan, how the pieces are saved
/// online and what goes with the account. Pure; the page and the dialogs show them.
struct PolkaAccountWords {
    let text: UIText

    /// The name and the line under it, «irina.s@example.com · вход выполнен»; the email is the name of one who gave none.
    func identity(name: String?, email: String?) -> (title: String, line: String) {
        let signedIn = text["polkaSettings.account.signedIn"]
        let known = [name, email].compactMap { $0 }.first { !$0.isEmpty }
        guard let known else { return (text["polkaSettings.account.noName"], signedIn) }
        guard let email, email != known else { return (known, signedIn) }
        return (known, text.format("polkaSettings.account.emailSignedIn", email, signedIn))
    }

    /// «Тариф: бесплатный»; while the API has not said it, that it is asked or did not answer, or that the sign-in ran out.
    func plan(_ plan: AccountPlan?, failed: Bool, expired: Bool) -> String {
        guard let plan else { return text[expired ? "polkaSettings.plan.expired" : failed ? "polkaSettings.plan.failed" : "polkaSettings.plan.asking"] }
        return text[plan.isPro ? "polkaSettings.plan.pro" : "polkaSettings.plan.free"]
    }

    /// The plan by its name alone, in the account's window (AC-06).
    func planName(_ plan: AccountPlan?, failed: Bool) -> String {
        guard let plan else { return text[failed ? "polkaAccount.unknown" : "polkaAccount.asking"] }
        return text[plan.isPro ? "polkaAccount.plan.pro" : "polkaAccount.plan.free"]
    }

    /// How many pieces are saved online, in the account's window (AC-06): «214 из 300», with Pro «214».
    func saved(on: Bool, kept: LibrarySync.Kept, isPro: Bool) -> String {
        guard on else { return text["polkaAccount.saving.off"] }
        switch kept {
        case .unknown: return text["polkaAccount.asking"]
        case .unreachable, .signInExpired: return text["polkaAccount.unknown"]
        case .pieces(let count, _):
            return isPro ? String(count) : text.format("polkaAccount.saving.ofFree", String(count), String(CloudSync.freeProjectsOnline))
        }
    }

    /// Under «Сохранять пьесы онлайн»: how many are saved (of the free ones without Pro) and when that was last seen, or
    /// why it is not known; then how many stay here because the free room is full.
    func saving(on: Bool, syncing: Bool, kept: LibrarySync.Kept, overQuota: Int, isPro: Bool, now: Date = Date()) -> String {
        guard on else { return text["polkaSettings.saving.off"] }
        guard !syncing else { return text["polkaSettings.saving.now"] }
        switch kept {
        case .unknown: return text["polkaSettings.saving.asking"]
        case .unreachable: return text["polkaSettings.saving.unreachable"]
        case .signInExpired: return text["polkaSettings.saving.expired"]
        case .pieces(let count, let listed):
            let saved = isPro ? text.format("polkaSettings.saving.kept", String(count))
                : text.format("polkaSettings.saving.keptOfFree", String(count), String(CloudSync.freeProjectsOnline))
            let line = text.format("polkaSettings.saving.last", saved, ago(listed, now: now))
            guard overQuota > 0 else { return line }
            return line + ". " + text.count("polkaSettings.saving.overQuota", overQuota)
        }
    }

    /// What goes for good with the account (B-161), a line each; a line that would name nothing is not there.
    func erased(others: Int, missing: Int, edited: Int) -> [String] {
        var lines: [String] = []
        if edited > 0 { lines.append(text.count("polkaSettings.delete.edited", edited)) }
        if others > 0 { lines.append(text.count(missing > 0 ? "polkaSettings.delete.otherCopies" : "polkaSettings.delete.copies", others)) }
        lines.append(text["polkaSettings.delete.profile"])
        return lines
    }

    /// Why the profile was not saved.
    func notSaved(_ why: ProfileNotSaved) -> String {
        switch why {
        case .readOnly: text["polkaSettings.readOnly"]
        case .failed: text["polkaSettings.profile.failed"]
        case .photoTooLarge: text["polkaSettings.profile.photoTooLarge"]
        }
    }

    /// «10 минут назад», «только что» within a minute.
    private func ago(_ date: Date, now: Date) -> String {
        guard let minutes = Calendar.current.dateComponents([.minute], from: date, to: now).minute, minutes > 0 else { return text["polkaSettings.saving.justNow"] }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: text.language)
        return formatter.localizedString(for: date, relativeTo: now)
    }
}
