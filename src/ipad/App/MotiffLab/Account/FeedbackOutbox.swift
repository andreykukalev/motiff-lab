import Foundation

/// The messages that wait for the network, and the one way any message goes: written to the iPad first and erased once it has
/// gone, so an app closed or ended in between loses none (MSG-10, MSG-14). The server knows a message sent twice for the same.
@MainActor
final class FeedbackOutbox: ObservableObject {
    /// What waits and may be read and deleted, the oldest first (MSG-15); a message the form is sending is not among them.
    @Published private(set) var waiting: [FeedbackWaiting] = []

    private let store: FeedbackStore
    private let sender: FeedbackSender
    /// The messages on their way now; none of them is sent a second time meanwhile.
    private var going: Set<UUID> = []
    private var isPassing = false

    init(store: FeedbackStore, sender: FeedbackSender) {
        self.store = store
        self.sender = sender
    }

    /// Sends what waits, now and each time the network comes back, for as long as the app lives.
    func follow() async {
        await refresh()
        await Connection.follow { [weak self] isOffline in
            if !isOffline { Task { await self?.sendWaiting() } }
        }
    }

    /// Sends a message of the form. Unless it has gone it stays among the files here, and the form says what becomes of it:
    /// it waits (`wait`) or comes back to be changed (`remove`). `isKept` is false where the iPad could not write it.
    func send(_ message: FeedbackMessage) async -> (answer: FeedbackAnswer, isKept: Bool) {
        guard let body = try? message.body() else { return (.failed, false) }
        going.insert(message.id)
        defer { going.remove(message.id) }
        let isKept = await store.add(message.id, body: body)
        let answer = await sender.send(body)
        if answer == .sent { await store.remove(message.id) }
        return (answer, isKept)
    }

    /// Each message that waits is tried once, in turn, until the network goes: back in the app, or the network is back.
    func sendWaiting() async {
        guard !isPassing else { return }
        isPassing = true
        defer { isPassing = false }
        await refresh()
        for message in waiting where !going.contains(message.id) {
            // Deleted by the musician while those before it went.
            guard let body = await store.body(of: message.id) else { continue }
            going.insert(message.id)
            let answer = await sender.send(body)
            going.remove(message.id)
            if answer == .sent { await remove(message.id) }
            if answer == .offline { return }
        }
    }

    /// The message goes from this iPad: the musician deleted it, or it is back in the form.
    func remove(_ id: UUID) async {
        await store.remove(id)
        waiting.removeAll { $0.id == id }
    }

    /// Reads again what waits here.
    func refresh() async {
        let kept = await store.waiting()
        waiting = kept.filter { !going.contains($0.id) }
    }
}
