import Foundation

/// The open piece's conversations with the assistant (brief 4.14.5; canvas B-132) and the one open in the panel. Each
/// change is made to the list and to the file alike (`AssistantStore.change`).
@MainActor
final class AssistantConversations: ObservableObject {
    /// The piece's conversations, the newest first.
    @Published private(set) var chats: [AssistantChat] = []
    /// The one open in the panel; nil for a new one with no question yet. A new one has its id from its first question
    /// on, before it is among `chats`.
    @Published private(set) var currentId: String?
    /// The conversations before are there and are not shown: their file cannot be read now, or is damaged
    /// (E-assistant-7); as a UI text key.
    @Published private(set) var unread: String?

    private let store: AssistantStore
    private var piece: String?
    /// The conversation deleted last, for «Вернуть».
    private var deleted: (chat: AssistantChat, wasOpen: Bool)?
    private var edits = 0

    init(store: AssistantStore) {
        self.store = store
    }

    var current: AssistantChat? { chats.first { $0.id == currentId } }

    /// The conversations of `key` (the piece's project; nil: a piece with none, whose conversations live while it is
    /// open), read off the main thread. The first time the newest one opens. Again, as the panel opens, the open one
    /// stays, and what the file did not take (the iPad was locked) is given to it anew. `earlier` tells the numbers the piece's
    /// bars had before 1.28, asked only for a conversation of then; nil while they are not known.
    func load(piece key: String?, earlier: () async -> EarlierBars? = { nil }) async {
        let first = piece != key
        piece = key
        guard let key else { return }
        var here: AssistantStore.Here
        var before: Int
        repeat {
            before = edits
            here = await store.read(key)
        } while edits != before
        guard piece == key else { return }
        unread = switch here {
        case .absent, .chats: nil
        case .unreadable: "padAssistant.chats.unreadable"
        case .damaged: "padAssistant.chats.damaged"
        }
        let kept = here.list
        let missing = first ? [] : chats.filter { mine in !kept.contains { $0.id == mine.id && $0.updated >= mine.updated } }
        chats = kept
        if !missing.isEmpty { change { chats in for chat in missing { Self.put(chat, in: &chats) } } }
        if first, currentId == nil { currentId = chats.first?.id }
        guard chats.contains(where: { $0.printedBars == nil }), let bars = await earlier(), piece == key else { return }
        change { chats in for index in chats.indices { chats[index].renumber(by: bars) } }
    }

    /// «Новый разговор»: empty until its first question.
    func startNew() {
        currentId = nil
    }

    func open(_ id: String) {
        guard chats.contains(where: { $0.id == id }) else { return }
        currentId = id
    }

    /// The conversation a question is asked in: the open one, or a new one named from now on (E-assistant-1).
    func asking() -> AssistantChat {
        if let current { return current }
        let new = AssistantChat(id: UUID().uuidString, started: Date(), updated: Date())
        currentId = new.id
        return new
    }

    /// The question asked in a new conversation got no answer: there is no conversation yet.
    func dropped(_ chat: AssistantChat) {
        if currentId == chat.id, current == nil { currentId = nil }
    }

    /// A question's exchange joins its conversation, which stays open or closed as it is (E-assistant-1). `answer` is the
    /// text the next question sends with it, or that of the parts of one that broke off; nil for a question with none.
    func join(_ exchange: AssistantExchange, to chat: AssistantChat, answer: String?) {
        let now = Date()
        change { chats in
            var joined = chats.first { $0.id == chat.id } ?? chat
            joined.join(exchange, answer: answer, at: now)
            Self.put(joined, in: &chats)
        }
    }

    /// «Обсудить»: a new conversation opens that begins with a question the app answered, `exchange`, whose answer is `answer` for the
    /// next turn. One begun so before with nothing asked in it since opens again instead.
    func discuss(_ exchange: AssistantExchange, answer: String) {
        if let begun = chats.first(where: { $0.exchanges.count == 1 && $0.exchanges[0].saysAs(exchange) }) { return open(begun.id) }
        var first = exchange
        first.id = UUID().uuidString
        startNew()
        join(first, to: asking(), answer: answer)
    }

    /// The question of `exchange`, kept with no answer, leaves its conversation to be asked again.
    func takeBack(_ exchange: AssistantExchange) {
        change { chats in
            for index in chats.indices { chats[index].exchanges.removeAll { $0.id == exchange.id } }
            chats.removeAll { $0.exchanges.isEmpty }
        }
        if current == nil { currentId = nil }
    }

    /// The question `id` as it is kept, in a conversation deleted meanwhile too; nil when it is in none.
    func kept(_ id: String) -> AssistantExchange? {
        (chats + (deleted.map { [$0.chat] } ?? [])).flatMap(\.exchanges).first { $0.id == id }
    }

    /// What the app had done for the question `id` once it was over, on the exchange as it is kept.
    func finished(_ id: String, _ done: SaidWords) {
        changeEach { if $0.id == id { $0.done = done } }
    }

    /// «Переименовать»: the conversation's own name; an empty one gives its first question back as its title.
    func rename(_ id: String, _ name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        change { chats in
            guard let index = chats.firstIndex(where: { $0.id == id }) else { return }
            chats[index].name = name.isEmpty ? nil : name
        }
    }

    /// «Удалить разговор», until `putBack`.
    func delete(_ id: String) {
        guard let chat = chats.first(where: { $0.id == id }) else { return }
        deleted = (chat, currentId == id)
        change { chats in chats.removeAll { $0.id == id } }
        if currentId == id { currentId = nil }
    }

    /// «Вернуть» after deleting: the conversation as it was, open again when it was and no other has been opened since.
    func putBack() {
        guard let (chat, wasOpen) = deleted else { return }
        deleted = nil
        change { chats in Self.put(chat, in: &chats) }
        if wasOpen, currentId == nil { currentId = chat.id }
    }

    /// The musician's decision on a draft of the notes, and why it could not be accepted when it could not.
    func decide(_ draft: String, _ state: AssistantDraftOffer.Decision, problem: String? = nil) {
        change { chats in
            for chat in chats.indices {
                for exchange in chats[chat].exchanges.indices { chats[chat].exchanges[exchange].mark(draft, state, problem: problem) }
            }
        }
    }

    /// The musician's decision on what was proposed in a draft.
    func decide(proposal: String, _ state: AssistantDraftOffer.Decision) {
        changeEach { $0.decide(proposal, state) }
    }

    /// The card of an observation as it is kept now; nil once its conversation is gone.
    func observation(_ id: String) -> AssistantObservationOffer? {
        chats.flatMap(\.exchanges).flatMap { $0.observations ?? [] }.first { $0.id == id }
    }

    /// An observation's card as it stands now, in a conversation deleted meanwhile too, which «Вернуть» may bring back.
    func put(_ offer: AssistantObservationOffer) {
        changeEach { $0.put(offer) }
    }

    /// Changes every exchange by `edit`, those of the conversation deleted last too, which «Вернуть» may bring back.
    private func changeEach(_ edit: @escaping @Sendable (inout AssistantExchange) -> Void) {
        if var chat = deleted?.chat {
            for exchange in chat.exchanges.indices { edit(&chat.exchanges[exchange]) }
            deleted?.chat = chat
        }
        change { chats in
            for chat in chats.indices {
                for exchange in chats[chat].exchanges.indices { edit(&chats[chat].exchanges[exchange]) }
            }
        }
    }

    private func change(_ edit: @escaping @Sendable (inout [AssistantChat]) -> Void) {
        edits += 1
        edit(&chats)
        if let piece { store.change(piece, edit) }
    }

    nonisolated private static func put(_ chat: AssistantChat, in chats: inout [AssistantChat]) {
        chats.removeAll { $0.id == chat.id }
        chats = AssistantStore.ordered(chats + [chat])
    }
}
