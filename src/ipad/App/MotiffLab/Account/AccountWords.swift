import Foundation

// The old interface's words for what Account's kept types tell by a code (v2.0 stage 0, docs/v20-kept-layer.md): it goes
// with `UIText` at the cutover, and no kept type reads it.

extension SyncConflict.Kind {
    /// Its name's key (`sync.in…`).
    var key: String {
        switch self {
        case .ideas: "sync.inIdeas"
        case .motifs: "sync.inMotifs"
        case .drafts: "sync.inDrafts"
        case .resumePoints: "sync.inResumePoints"
        case .bookmarks: "sync.inBookmarks"
        case .marks: "sync.inMarks"
        case .phrases: "sync.inPhrases"
        case .notes: "sync.inNotes"
        case .details: "sync.inDetails"
        case .other: "sync.inOther"
        }
    }
}

extension SyncConflict {
    /// What the player is told (`sync.conflict`): "«Für Elise» изменили на двух устройствах по-разному (идеи, пометки).
    /// Версия, сохранённая раньше, лежит рядом: «Für Elise (прежняя копия, …)»."
    func line(_ text: UIText) -> String {
        text.format("sync.conflict", title, kinds.map { text[$0.key] }.joined(separator: ", "), copyTitle)
    }
}

extension ServerEnvironment {
    /// The environment's name in Settings: «Основное» or «Тестовое».
    var nameKey: String { "environment.\(rawValue)" }
}

extension TestLibrary.Refusal {
    /// Its line's key in Settings · About.
    var key: String {
        switch self {
        case .notTest: "testLibrary.notTest"
        case .busy: "testLibrary.busy"
        case .onlineFailed: "testLibrary.onlineFailed"
        case .notDevelop: "testLibrary.notDevelop"
        }
    }
}

extension Account {
    /// Why the last sign-in did not work, in the interface's language; nil once one starts again.
    var problem: String? { signInFailure?.words(.current) }
}

extension Account.OnlineDeletion {
    /// What the player is told under the button; nil when it went or nothing was asked.
    var problemKey: String? {
        switch self {
        case .readOnly: "account.deleteReadOnly"
        case .failed: "account.deleteFailed"
        case .done, .signedOut, .busy: nil
        }
    }
}

extension SignInFailure {
    func words(_ text: UIText) -> String {
        detail.map { "\(text["account.signInFailed"]) (\($0))" } ?? text["account.signInFailed"]
    }
}

extension ProfileNotSaved {
    func words(_ text: UIText) -> String {
        switch self {
        case .readOnly: text["environment.notSaved"]
        case .failed: text["profile.notSaved"]
        case .photoTooLarge: text["profile.photoTooLarge"]
        }
    }
}
