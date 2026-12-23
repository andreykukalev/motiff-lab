import Foundation

/// What a question sends, as the musician agrees to it (ADR 0045 section 4; brief 4.14.6; canvas B-24d, B-98, B-160):
/// music-core's list (`assistant.consent`), whose words are the texts "padAssistant.consent.…". What is on it is
/// music-core's; the card and the page «ИИ» only show it.
struct AssistantConsentList: Decodable, Equatable, Sendable {
    /// What every key of its words starts with: the card's, the page's and the items'.
    static let words = "padAssistant.consent."

    struct Item: Decodable, Equatable, Sendable {
        let id: String
        /// Added since the list agreed to.
        let new: Bool

        var key: String { "\(AssistantConsentList.words)item.\(id)" }
    }

    /// `given`: the list agreed to covers a question now; `again`: another list, or another company, was agreed to.
    enum State: String, Decodable, Sendable {
        case first, again, given
    }

    let version: String
    /// The company whose model answers, nil until it is chosen (Andrei, 2026-12-22: named before the release).
    let provider: String?
    let state: State
    let items: [Item]

    /// «Новое»: empty for a first consent and when only the company changed, which are asked with one list.
    var added: [Item] { items.filter(\.new) }

    /// The text key of the card's title: «Ассистент будет получать больше» only when it will.
    var title: String { added.isEmpty ? "padAssistant.consent.title" : "padAssistant.consent.titleMore" }

    /// «Как и раньше», in one line: «Ноты выбранного места, факты о месте и обо всей пьесе, ваш вопрос и разговор.»
    func asBefore(_ text: UIText) -> String {
        let line = items.filter { !$0.new }.map { text[$0.key] }.joined(separator: ", ")
        return line.prefix(1).uppercased() + line.dropFirst() + "."
    }

    /// Where it goes: the app's server and the model behind it, with its company once there is one.
    func goes(_ text: UIText) -> String {
        provider.map { text.format("padAssistant.consent.goesTo", $0) } ?? text["padAssistant.consent.goes"]
    }
}

/// The list the musician agreed to, kept on this iPad with its days: a consent withdrawn keeps what it was given to, so
/// what is «новое» still counts from there.
struct AssistantAgreement: Codable, Equatable, Sendable {
    var version: String
    var provider: String?
    /// nil for a consent of 1.x, which kept no day.
    var agreed: Date?
    var withdrawn: Date?

    /// As a turn and `assistant.consent` name it.
    var json: JSONValue {
        .object(["version": .string(version), "provider": provider.map { JSONValue.string($0) } ?? .null])
    }
}

/// The assistant's one consent on this iPad (ADR 0045 section 4): what was agreed to and music-core's list as it is now.
/// Nothing goes to the assistant without it (`covering`); the API refuses a turn under another list as well.
@MainActor
final class AssistantConsent: ObservableObject {
    /// 1.x kept a word here for its consent; what is kept since is an `AssistantAgreement`.
    static let key = "ml-assistant-consent"
    /// The list of 1.x, as music-core names it (`AssistantConsent.FirstVersion`).
    private static let firstVersion = "1"

    @Published private(set) var agreement: AssistantAgreement?
    /// The list with what is new since `agreement`; nil until `refresh` has read it.
    @Published private(set) var list: AssistantConsentList?

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let kept = defaults.data(forKey: Self.key) {
            agreement = try? JSONDecoder().decode(AssistantAgreement.self, from: kept)
        } else if defaults.string(forKey: Self.key) != nil {
            agreement = AssistantAgreement(version: Self.firstVersion)
        }
    }

    /// Whether a question may go now.
    var isGiven: Bool { list?.state == .given && agreement?.withdrawn == nil }

    /// Reads music-core's list again, against what was agreed to.
    func refresh() async {
        list = await Self.list(against: agreement)
    }

    private static func list(against agreement: AssistantAgreement?) async -> AssistantConsentList? {
        let request = JSONValue.object(agreement.map { ["agreed": $0.json] } ?? [:]).text
        let answer = await MusicCore.run { PieceCore.sendWithoutPiece(.assistantConsent, request) }
        return FacadeAnswer.decode(AssistantConsentList.self, answer, of: "assistant.consent")
    }

    /// The agreement a question goes under, or nil when none covers it: then nothing is sent.
    func covering() async -> AssistantAgreement? {
        if list == nil { await refresh() }
        return isGiven ? agreement : nil
    }

    /// «Согласиться», «Дать согласие»: to the list shown. «Не сейчас» changes nothing.
    func agree(at now: Date = Date()) async {
        guard let list else { return }
        let agreed = AssistantAgreement(version: list.version, provider: list.provider, agreed: now)
        // Read before it is kept, so the page never shows the new agreement beside what was new for the one before.
        let covered = await Self.list(against: agreed)
        keep(agreed)
        self.list = covered
    }

    /// «Отозвать согласие»: no question goes until it is given again; the conversations stay on the iPad.
    func withdraw(at now: Date = Date()) {
        guard var given = agreement else { return }
        given.withdrawn = now
        keep(given)
    }

    private func keep(_ agreement: AssistantAgreement) {
        self.agreement = agreement
        guard let data = try? JSONEncoder().encode(agreement) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
