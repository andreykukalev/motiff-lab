import Foundation

/// The rows of the stack while the list under a piece's title, or the library's section, is open (instruction of 30 December, part 11): the stack in its order; a piece
/// taken off stays where it was, so a second touch puts it back there; and «Недавние» as they were when the list opened, so that no
/// row goes from under the finger.
struct PolkaStackShown: Equatable {
    private(set) var rows: [LibraryEntry]
    /// The pieces opened last that were neither on the stack nor on the screen, a few.
    let recent: [LibraryEntry]

    init(stack: [LibraryEntry], recent: [LibraryEntry] = [], open: URL? = nil) {
        rows = stack
        let there = Set(stack.map(\.url))
        self.recent = Array(recent.filter { !there.contains($0.url) && $0.url != open }.prefix(PolkaStackMeasure.recent))
    }

    /// The ids of its pieces from top to bottom, for the stack to put one back at its place (`LibraryStack.put`).
    var order: [String] { rows.compactMap(\.project) }

    /// The stack is this now: its pieces in its order, each piece taken off after the one it stood under.
    mutating func follow(_ stack: [LibraryEntry]) {
        let there = Set(stack.map(\.url))
        var next = stack
        var above: URL?
        for row in rows {
            if !there.contains(row.url) {
                let at = above.flatMap { above in next.firstIndex { $0.url == above } }.map { $0 + 1 } ?? 0
                next.insert(row, at: at)
            }
            above = row.url
        }
        rows = next
    }

    /// The library's pieces are these now: the row of a piece it has no longer goes, one renamed says its new name.
    mutating func match(_ library: [LibraryEntry]) {
        let now = Dictionary(library.map { ($0.url, $0) }, uniquingKeysWith: { first, _ in first })
        rows = rows.compactMap { now[$0.url] }
    }

    /// The rows as a grip has put them; the stack follows.
    mutating func arrange(_ order: [URL]) {
        rows.sort { (order.firstIndex(of: $0.url) ?? 0) < (order.firstIndex(of: $1.url) ?? 0) }
    }

    /// A piece put on the stack and taken back: its row goes too.
    mutating func drop(_ entry: LibraryEntry) {
        rows.removeAll { $0.url == entry.url }
    }

    /// The piece of the stack that stands after `url`, which `held` tells; nil at the end.
    func next(after url: URL, where held: (LibraryEntry) -> Bool) -> LibraryEntry? {
        guard let at = rows.firstIndex(where: { $0.url == url }) else { return nil }
        return rows[(at + 1)...].first(where: held)
    }
}
