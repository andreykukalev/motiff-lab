import Foundation

/// «Написать нам» (behavior.md, part 13; MSG-01…MSG-17): the one message being written and what becomes of it. It outlives the
/// window, which may be closed while the message goes. A message being sent is the outbox's; the form keeps the draft until it
/// is known that the musician will not need it again.
@MainActor
final class FeedbackForm: ObservableObject {
    /// What the window shows.
    enum Phase: Equatable {
        case writing, sending
        /// The server did not answer: the form as it was, «Отправить ещё раз» (MSG-13).
        case failed
        /// It has gone; where the answer will come, nil where there is none to come (MSG-11, MSG-12).
        case sent(answerTo: String?)
        /// No network: it goes by itself (MSG-14).
        case waiting
    }

    /// The message in the form; nil while the window is closed and nothing goes.
    @Published private(set) var draft: FeedbackDraft?
    @Published private(set) var picture: Data?
    @Published private(set) var phase = Phase.writing
    /// The draft was begun before: «Вы начали писать сегодня в 14:05» and «Начать заново» (MSG-17).
    @Published private(set) var isReturned = false
    /// The address the server could not answer to, until it is changed.
    @Published private(set) var refusedAddress: String?

    private let store: FeedbackStore
    private let outbox: FeedbackOutbox
    private let facts: @MainActor () -> FeedbackFacts
    private var isOpen = false
    /// Where the window was opened now, for «Начать заново», with the picture taken there.
    private var here: (origin: FeedbackOrigin, picture: Data?)?
    private var keeping: Task<Void, Never>?

    init(store: FeedbackStore, outbox: FeedbackOutbox, facts: @escaping @MainActor () -> FeedbackFacts = { .now() }) {
        self.store = store
        self.outbox = outbox
        self.facts = facts
    }

    /// What the address is, the server's refusal of it told like the form's own.
    var address: FeedbackAddress {
        guard let draft else { return .none }
        return refusedAddress == FeedbackAddress.trimmed(draft.email) ? .wrong : draft.address
    }

    /// «Отправить» answers a touch.
    var maySend: Bool { (phase == .writing || phase == .failed) && draft?.mayGo == true && address != .wrong }

    // MARK: The window

    /// The window opens from a place, with the picture of the screen taken there. A draft kept is the one that shows, wherever
    /// it was begun; a message on its way shows as it goes.
    func open(from origin: FeedbackOrigin, picture taken: Data? = nil) async {
        isOpen = true
        here = (origin, taken)
        if phase == .sending { return }
        phase = .writing
        if let kept = await store.draft() {
            (draft, picture, isReturned) = (kept.draft, kept.picture, true)
        } else {
            begin()
        }
    }

    /// The window closes; true where the musician's words were kept as a draft, which is told with «Вернуться» (MSG-16).
    func close() async -> Bool {
        isOpen = false
        if phase == .sending { return false }
        keeping?.cancel()
        let kept = phase == .writing || phase == .failed ? draft.map { ($0, picture) } : nil
        forget()
        guard let (draft, picture) = kept else { return false }
        if draft.isUntouched {
            await store.removeDraft()
            return false
        }
        await store.keep(draft, picture: picture)
        return true
    }

    /// «Начать заново»: the draft is erased, and the form is as this place opens it.
    func startOver() async {
        keeping?.cancel()
        begin()
        await store.removeDraft()
    }

    // MARK: Writing

    /// The musician changes the message; what they write is kept soon after, so an app that ends loses none of it.
    func change(_ edit: (inout FeedbackDraft) -> Void) {
        guard phase == .writing || phase == .failed, var changed = draft else { return }
        edit(&changed)
        guard changed != draft else { return }
        draft = changed
        if refusedAddress != FeedbackAddress.trimmed(changed.email) { refusedAddress = nil }
        keepSoon()
    }

    /// Another picture, chosen from Photos where no screen was taken, or none.
    func choose(picture chosen: Data?) {
        picture = chosen
        change { $0.addsPicture = chosen != nil }
        keepSoon()
    }

    // MARK: Sending

    /// «Отправить» and «Отправить ещё раз». The window may be closed meanwhile; then a server that does not answer is not
    /// something to come back for: the message waits and goes by itself.
    func send() async {
        guard maySend, let draft else { return }
        keeping?.cancel()
        phase = .sending
        let message = draft.message(picture: picture)
        let (answer, isKept) = await outbox.send(message)
        switch answer {
        case .sent: await finish(.sent(answerTo: message.email))
        case .offline where isKept: await finish(.waiting)
        case .failed where isKept && !isOpen: await finish(.waiting)
        default: await comeBack(answer, message)
        }
    }

    /// The message needs the musician no more: the draft goes.
    private func finish(_ end: Phase) async {
        await store.removeDraft()
        await outbox.refresh()
        phase = end
        (draft, picture, isReturned) = (nil, nil, false)
        if !isOpen { forget() }
    }

    /// The message is in the form again, as it was; out of the window it is the draft kept.
    private func comeBack(_ answer: FeedbackAnswer, _ message: FeedbackMessage) async {
        if let draft { await store.keep(draft, picture: picture) }
        await outbox.remove(message.id)
        refusedAddress = answer == .badAddress ? message.email : nil
        phase = answer == .badAddress ? .writing : .failed
        if !isOpen { forget() }
    }

    private func begin() {
        guard let here else { return }
        draft = FeedbackDraft(from: here.origin, facts: facts())
        (picture, isReturned, refusedAddress, phase) = (here.picture, false, nil, .writing)
    }

    private func forget() {
        (draft, picture, isReturned, refusedAddress, phase, here) = (nil, nil, false, nil, .writing, nil)
    }

    private func keepSoon() {
        keeping?.cancel()
        keeping = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled, let self, let draft = self.draft else { return }
            if draft.isUntouched {
                await self.store.removeDraft()
            } else {
                await self.store.keep(draft, picture: self.picture)
            }
        }
    }
}
