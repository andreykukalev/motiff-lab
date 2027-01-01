import Foundation

/// The stack's step of a sync (decision record 0054; docs/stack-file.md, "On the iPad"): the one online read, made one with
/// the stack here by music-core (`stack.resolve`), kept here and, where the copy online says less, sent over the copy read.
/// It runs at the end of a pass and by itself soon after the stack changed (`Workspace/LibrarySync`).
struct StackSync {
    let online: OnlineProjects
    let store: any SharedStackStore
    let folder: URL
    /// Who is signed in, as `CloudSync.account`.
    let account: String?
    /// This iPad's clock, in milliseconds since 1970.
    var clock: @Sendable () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1000) }

    /// Two clocks this near are one: the server's `Date` has whole seconds, and an answer takes its time.
    private static let near: Int64 = 2000
    /// How often it begins again when another iPad saved meanwhile.
    private static let tries = 3

    func run() async {
        for _ in 0..<Self.tries {
            guard await step() == .changedOnline else { return }
        }
    }

    /// One step: what the server said of a stack sent; nil when nothing was to be sent or could be done.
    private func step() async -> OnlineProjects.Sent? {
        let fetched: OnlineProjects.LibraryCopy?
        switch await online.fetch(.stack) {
        case .success(let got): fetched = got
        case .failure(.notFound): fetched = nil
        case .failure: return nil
        }
        guard let here = await store.current(in: folder) else { return nil }
        // Erased online, or another account's: the stack stays here and goes online only once it changes here.
        if fetched == nil, let known = here.online, known.agreed > 0, here.stack.latest <= known.agreed { return nil }
        let met = here.online.map { $0.met && $0.account == account } ?? false
        let ahead = drift(fetched?.answered) ?? here.online?.clock ?? 0
        guard let answer = await resolve(here, fetched?.file, known: met, now: clock() + ahead) else { return nil }
        var known = StackOnline(account: account, met: met || fetched != nil, agreed: answer.file == nil ? answer.stack.latest : 0, clock: ahead)
        guard await store.keep(answer.stack, known, over: here, in: folder), let file = answer.file else { return nil }
        let sent = await online.upload(.stack, file: file, ifMatch: fetched?.etag)
        if case .saved = sent {
            let kept = StackCopy(stack: answer.stack, online: known, formerIds: here.formerIds)
            (known.met, known.agreed) = (true, answer.stack.latest)
            _ = await store.keep(answer.stack, known, over: kept, in: folder)
        }
        return sent
    }

    /// The two stacks made one, and the file to send; nil when the copy online is a later build's or cannot be read: it is
    /// left alone, with the stack here.
    private func resolve(_ here: StackCopy, _ online: String?, known: Bool, now: Int64) async -> (stack: SharedStack, file: String?)? {
        guard let data = try? JSONEncoder().encode(here.stack), let object = try? JSONSerialization.jsonObject(with: data) else { return nil }
        var fields: [String: Any] = ["here": object, "known": known, "now": now, "pieces": here.formerIds.map { ["id": $0.key, "formerIds": $0.value] as [String: Any] }]
        if let online { fields["online"] = online }
        guard let answer = await PieceCore.answer(.stackResolve, fields), answer["readOnly"] as? Bool == false, let kept = answer["stack"],
              let body = try? JSONSerialization.data(withJSONObject: kept), let stack = try? JSONDecoder().decode(SharedStack.self, from: body)
        else { return nil }
        return (stack, answer["file"] as? String)
    }

    /// How far the server's clock is ahead of this iPad's, by the time it answered.
    private func drift(_ answered: Date?) -> Int64? {
        answered.map { Int64($0.timeIntervalSince1970 * 1000) - clock() }.map { abs($0) < Self.near ? 0 : $0 }
    }
}
