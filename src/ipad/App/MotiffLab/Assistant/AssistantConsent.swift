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
/// Nothing goes to the assistant without it (`covering`); the API refuses a turn under another list as well. It is given to
/// the company of the model chosen (`model`), and kept for each apart: another company is asked about once, not at every change.
@MainActor
final class AssistantConsent: ObservableObject {
    /// 1.x kept a word here for its consent; what is kept since is an `AssistantAgreement`.
    static let key = "ml-assistant-consent"
    /// The list of 1.x, as music-core names it (`AssistantConsent.FirstVersion`).
    private static let firstVersion = "1"

    @Published private(set) var agreement: AssistantAgreement?
    /// The list with what is new since `agreement`; nil until `refresh` has read it.
    @Published private(set) var list: AssistantConsentList?

    /// Whose model answers, as the musician chose it; the relay takes its key from here too.
    let model: AssistantModelChoice
    /// Whose model `agreement` and `list` are for; `refresh` follows `model`.
    private var source: AssistantModelSource
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, model: AssistantModelChoice? = nil) {
        self.defaults = defaults
        let chosen = model ?? AssistantModelChoice(defaults: defaults)
        self.model = chosen
        source = chosen.source
        agreement = Self.kept(for: chosen.source, in: defaults)
    }

    /// Whether a question may go now.
    var isGiven: Bool { source == model.source && list?.state == .given && agreement?.withdrawn == nil }

    /// Reads music-core's list again, against what was agreed to for the model chosen now.
    func refresh() async {
        if source != model.source {
            source = model.source
            list = nil
            agreement = Self.kept(for: source, in: defaults)
        }
        let asked = source
        let read = await Self.list(against: agreement, for: asked)
        if asked == source { list = read }
    }

    /// Where the agreement for `source` is kept: the app's model where it has always been.
    private static func key(for source: AssistantModelSource) -> String {
        source == .motiff ? key : "\(key)-\(source.rawValue)"
    }

    /// Where the agreements are kept, each model's own.
    static var keys: [String] { AssistantModelSource.allCases.map(key(for:)) }

    private static func kept(for source: AssistantModelSource, in defaults: UserDefaults) -> AssistantAgreement? {
        if let kept = defaults.data(forKey: key(for: source)) { return try? JSONDecoder().decode(AssistantAgreement.self, from: kept) }
        return defaults.string(forKey: key(for: source)).map { _ in AssistantAgreement(version: firstVersion) }
    }

    private static func list(against agreement: AssistantAgreement?, for source: AssistantModelSource) async -> AssistantConsentList? {
        var fields = agreement.map { ["agreed": $0.json] } ?? [:]
        fields["provider"] = source.company.map(JSONValue.string)
        let request = JSONValue.object(fields).text
        let answer = await MusicCore.run { PieceCore.sendWithoutPiece(.assistantConsent, request) }
        return FacadeAnswer.decode(AssistantConsentList.self, answer, of: "assistant.consent")
    }

    /// The agreement a question goes under, or nil when none covers it: then nothing is sent. `asked`: whose model it goes
    /// to, which stays its own though another is chosen meanwhile; nil for the one chosen now.
    func covering(_ asked: AssistantModelSource? = nil) async -> AssistantAgreement? {
        if list == nil || source != model.source { await refresh() }
        let asked = asked ?? model.source
        guard let given = Self.kept(for: asked, in: defaults), await Self.list(against: given, for: asked)?.state == .given else { return nil }
        return stands(given, for: asked) ? given : nil
    }

    /// Whether `given`, which a question to the model of `asked` went under, still stands: not withdrawn, nor another list
    /// agreed to since.
    func stands(_ given: AssistantAgreement, for asked: AssistantModelSource) -> Bool {
        guard let now = Self.kept(for: asked, in: defaults) else { return false }
        return now.withdrawn == nil && now.json == given.json
    }

    /// «Согласиться», «Дать согласие»: to the list shown. «Не сейчас» changes nothing.
    func agree(at now: Date = Date()) async {
        guard let list, source == model.source else { return }
        let asked = source
        let agreed = AssistantAgreement(version: list.version, provider: list.provider, agreed: now)
        // Read before it is kept, so the page never shows the new agreement beside what was new for the one before.
        let covered = await Self.list(against: agreed, for: asked)
        // Another model chosen meanwhile: this was not agreed to for it.
        guard asked == source else { return }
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
        defaults.set(data, forKey: Self.key(for: source))
    }
}
