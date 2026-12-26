import Foundation

/// Whose model answers the assistant's questions (ADR 0045 section 4, of 2026-12-26).
enum AssistantModelSource: String, CaseIterable, Sendable {
    /// The app's own model, which its server chooses.
    case motiff
    /// Claude, on a key of the musician's own.
    case claude

    /// The company the consent names for it, as music-core has it (`AssistantConsent.Claude`); nil for the app's model.
    var company: String? { self == .claude ? "Anthropic" : nil }
}

/// The model the musician chose on this iPad («ИИ» of «Настройки») and their own key for it. The key is only in the iPad's
/// keychain and goes with each question to the app's server (`AssistantRelay`), which does not keep it: it is in no file, no
/// log and nothing saved online, and what is shown of it is its end.
@MainActor
final class AssistantModelChoice: ObservableObject {
    static let key = "ml-assistant-model"
    /// How a Claude Console key begins, as the server takes it (`OwnKeyModels`). A subscription's sign-in token, which would
    /// use up the subscription's own limits and which an app may not use, begins otherwise.
    private static let keyStart = "sk-ant-api"

    /// What the panel looks at to ask again how things stand.
    struct Standing: Equatable {
        var source: AssistantModelSource
        /// The last signs of the key kept; nil while there is none.
        var keyEnd: String?
    }

    @Published private(set) var standing: Standing
    private let defaults: UserDefaults
    private let safe: KeySafe

    init(defaults: UserDefaults = .standard, safe: KeySafe = KeychainItem(name: "ml-assistant-claude-key")) {
        self.defaults = defaults
        self.safe = safe
        standing = Standing(source: defaults.string(forKey: Self.key).flatMap(AssistantModelSource.init(rawValue:)) ?? .motiff, keyEnd: safe.read().map(Self.end(of:)))
    }

    var source: AssistantModelSource { standing.source }

    /// What a question goes with; read from the keychain for each.
    var route: AssistantRelay.Model { source == .claude ? .ownKey(safe.read()) : .app }

    func choose(_ source: AssistantModelSource) {
        defaults.set(source.rawValue, forKey: Self.key)
        standing.source = source
    }

    /// Why a key was not kept.
    enum KeyProblem: String {
        /// Not a Claude Console key by its beginning.
        case notAKey
        /// The keychain did not take it.
        case notKept
    }

    /// Keeps the key typed or pasted; nil once it is kept.
    func keep(key typed: String) -> KeyProblem? {
        let key = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard key.hasPrefix(Self.keyStart), !key.contains(where: \.isWhitespace) else { return .notAKey }
        guard safe.write(key) else { return .notKept }
        standing.keyEnd = Self.end(of: key)
        return nil
    }

    /// Forgets the key on this iPad; the model chosen stays, and questions wait for another key. False when the keychain
    /// would not let it go, and then it is still shown.
    func forgetKey() -> Bool {
        guard safe.write(nil) else { return false }
        standing.keyEnd = nil
        return true
    }

    private nonisolated static func end(of key: String) -> String { String(key.suffix(4)) }
}
