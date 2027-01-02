import Foundation

/// The stack as it goes between the musician's iPads (decision record 0054; docs/stack-file.md): music-core's
/// `stack.resolve` takes it as "here" and answers it as "stack". Times are milliseconds since 1970 by the server's clock.
struct SharedStack: Codable, Equatable, Sendable {
    /// A piece and when it was last put on the stack, or taken off it.
    struct Action: Codable, Equatable, Sendable {
        let id: String
        let at: Int64
    }

    /// The pieces on the stack, in the musician's order.
    var pieces: [Action] = []
    /// The pieces taken off, the latest first.
    var removed: [Action] = []
    /// When the order was last changed; 0 when it never was.
    var arranged: Int64 = 0
    var playlist: String?
    /// When `playlist` last changed; 0 when it never did.
    var linked: Int64 = 0

    /// Every field is there, "playlist" null without one: music-core refuses a stack that lacks a field.
    func encode(to encoder: Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(pieces, forKey: .pieces)
        try fields.encode(removed, forKey: .removed)
        try fields.encode(arranged, forKey: .arranged)
        try fields.encode(playlist, forKey: .playlist)
        try fields.encode(linked, forKey: .linked)
    }

    /// The time of the last action of all.
    var latest: Int64 { max((pieces + removed).map(\.at).max() ?? 0, arranged, linked) }
}

/// What this iPad knows of the stack online, kept with the stack; none until the first sync.
struct StackOnline: Codable, Equatable, Sendable {
    /// The account the copy is of, as `SyncRecord.account`.
    var account: String?
    /// The two stacks are one: a copy online was read into the one here, or the one here was sent. Until then they are united.
    var met = false
    /// The last action both hold; 0 while what this iPad has is not online yet.
    var agreed: Int64 = 0
    /// How far the server's clock is ahead of this iPad's, in milliseconds.
    var clock: Int64 = 0
}

/// The stack here, as a sync reads it.
struct StackCopy: Equatable, Sendable {
    let stack: SharedStack
    let online: StackOnline?
    /// The library's pieces known by other ids before, each by its id now.
    let formerIds: [String: [String]]
}

/// The stack as the sync reads and writes it (`Account/StackSync`): the library's `LibraryStack` keeps it.
@MainActor
protocol SharedStackStore: AnyObject, Sendable {
    /// The stack of `folder`; nil when it cannot be read now, or the library shows another folder's.
    func current(in folder: URL) -> StackCopy?

    /// Keeps `stack` and what is known online in place of `copy`, only while that is still the one here: a change the
    /// musician made while the sync ran is never written over. False when nothing was written.
    func keep(_ stack: SharedStack, _ online: StackOnline, over copy: StackCopy, in folder: URL) -> Bool

    /// `stack` is online for `account` now. Notes that alone, also when the musician has changed the stack here since.
    func saved(_ stack: SharedStack, as account: String?, in folder: URL)
}
