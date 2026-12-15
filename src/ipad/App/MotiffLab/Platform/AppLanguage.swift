import Foundation

/// The interface's language on this iPad (Andrei, 2026-11-15): Russian or English, the player's choice kept on the device,
/// else the iPad's own. The one owner of that choice: what the app asks music-core and the assistant to write in a language
/// follows it, and the interface's words (`UIText`) are read in it. No words here.
enum AppLanguage {
    /// The languages the interface speaks, music-core's choices for `appearance.language`, Russian first.
    static let all = ["ru", "en"]
    /// Where the player's own choice is kept on this iPad; nothing is kept until they pick one (Andrei, 2026-11-15).
    static let key = "motiff.language"

    /// The language now: the one picked, else the iPad's.
    static var current: String { chosen() }

    /// The interface's language: the one picked in Settings and kept in `store`, else Russian when the iPad prefers it,
    /// else English.
    static func chosen(in store: UserDefaults = .standard, preferred: [String] = Locale.preferredLanguages) -> String {
        if let picked = store.string(forKey: key), all.contains(picked) { return picked }
        return preferred.first?.hasPrefix("ru") == true ? "ru" : "en"
    }
}
