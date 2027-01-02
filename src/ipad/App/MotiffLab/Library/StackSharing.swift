import Foundation

/// What this iPad's stack carries for the musician's other iPads (decision record 0054): when each piece was last put on it
/// or taken off, when the order and the playlist changed, and what is known of the stack online. Pure; kept with the stack
/// (`PieceStackFile`). Only the musician's changes are noted: what the library changes by itself (a file gone, a piece under
/// a new id) says nothing to the other iPads.
struct StackSharing: Codable, Equatable, Sendable {
    private var put: [String: Int64] = [:]
    private var removed: [String: Int64] = [:]
    private var arranged: Int64 = 0
    private var linked: Int64 = 0
    /// None until the stack first met the one online: then it is this iPad's alone.
    private(set) var online: StackOnline?

    init() {}

    /// As the sync made it.
    init(_ stack: SharedStack, _ online: StackOnline) {
        put = Self.times(stack.pieces)
        removed = Self.times(stack.removed)
        (arranged, linked) = (stack.arranged, stack.linked)
        self.online = online
    }

    /// The musician's change from `before` to `after`, made at `now` by this iPad's clock. It is later than every action
    /// this iPad has seen, also one of an iPad whose clock is ahead.
    func noting(from before: PieceStack, to after: PieceStack, at now: Int64) -> StackSharing {
        let at = max(now + (online?.clock ?? 0), shared(before).latest + 1)
        var next = self
        for id in before.ids where !after.holds(id) {
            next.put[id] = nil
            next.removed[id] = at
        }
        let came = after.ids.filter { !before.holds($0) }
        for id in came {
            next.put[id] = at
            next.removed[id] = nil
        }
        // At the end is where a piece put goes: anywhere else is another order.
        if after.ids != before.ids.filter(after.holds) + came { next.arranged = at }
        if after.playlist != before.playlist { next.linked = at }
        return next
    }

    /// These times with `stack` known to be online.
    func knowing(saved stack: SharedStack) -> StackSharing {
        var next = self
        next.online?.met = true
        next.online?.agreed = max(online?.agreed ?? 0, stack.latest)
        return next
    }

    /// `stack` with the times noted of it, as the sync sends it.
    func shared(_ stack: PieceStack) -> SharedStack {
        let off = removed.filter { !stack.holds($0.key) }.map { SharedStack.Action(id: $0.key, at: $0.value) }
        return SharedStack(pieces: stack.ids.map { .init(id: $0, at: put[$0] ?? 0) },
                           removed: off.sorted { ($1.at, $0.id) < ($0.at, $1.id) },
                           arranged: arranged, playlist: stack.playlist, linked: linked)
    }

    private static func times(_ actions: [SharedStack.Action]) -> [String: Int64] {
        Dictionary(actions.map { ($0.id, $0.at) }, uniquingKeysWith: max)
    }
}
