import Foundation

/// «Стопка» (brief 4.1.22; behavior.md, part 11): the pieces the musician works on now, in their own order, one for the
/// app and without a name. Its rules alone, pure: each change answers the stack after it. What keeps and shows it is
/// `LibraryStack`; its file, `PieceStackFile`.
struct PieceStack: Codable, Equatable, Sendable {
    /// A piece on the stack: its project's id, as the playlists hold it, and its project file's name in the library's
    /// folder; no file for one taken from a playlist that is not on this iPad (saved online only): it keeps its place,
    /// unseen, until it comes.
    struct Item: Codable, Equatable, Sendable {
        let id: String
        var file: String?
    }

    /// What the library holds, for `following`.
    struct Shelf: Sendable {
        struct Piece: Sendable {
            let file: String
            let id: String
            var formerIds: [String] = []
        }

        /// The names of the project files in the folder, those that cannot be read too.
        let files: Set<String>
        /// The pieces read from them.
        let pieces: [Piece]
        /// The pieces some playlist holds; nil while the playlists cannot be read.
        let onPlaylists: Set<String>?
        /// The stack is on the musician's other iPads too: a piece that is not here may be there.
        var isShared = false
    }

    /// The pieces in the musician's order, each once.
    private(set) var items: [Item] = []
    /// The playlist the stack was taken from or saved as last; none once it was joined with one, emptied or never saved.
    private(set) var playlist: String?

    private enum CodingKeys: String, CodingKey {
        case items = "pieces", playlist
    }

    var ids: [String] { items.map(\.id) }

    func holds(_ id: String) -> Bool { items.contains { $0.id == id } }

    /// The pieces that are not on this iPad, unseen here.
    var away: [Item] { items.filter { $0.file == nil } }

    // MARK: - The musician's changes

    /// The piece put on the stack: at the end, or for one of `shown` (an order that has it: the stack before a piece was
    /// taken off, a playlist) at its place there. One already on the stack stays where it is.
    func putting(_ item: Item, inOrderOf shown: [String] = []) -> PieceStack {
        guard !holds(item.id) else { return self }
        var next = self
        if let place = shown.firstIndex(of: item.id) {
            let before = shown[..<place].last(where: holds)
            next.items.insert(item, at: before.flatMap { id in items.firstIndex { $0.id == id } }.map { $0 + 1 } ?? 0)
        } else {
            next.items.append(item)
        }
        return next
    }

    /// The pieces taken off; a stack left empty comes from no playlist any more.
    func removing(_ ids: Set<String>) -> PieceStack {
        var next = self
        next.items.removeAll { ids.contains($0.id) }
        return next.items.isEmpty ? PieceStack() : next
    }

    /// The piece moved before another, or to the end; before itself or a piece not here it stays.
    func moving(_ id: String, before: String?) -> PieceStack {
        guard let item = items.first(where: { $0.id == id }), before != id else { return self }
        var next = self
        next.items.removeAll { $0.id == id }
        guard let before else {
            next.items.append(item)
            return next
        }
        guard let place = next.items.firstIndex(where: { $0.id == before }) else { return self }
        next.items.insert(item, at: place)
        return next
    }

    /// The stack that is `playlist` now (nil: no playlist), of these pieces in their order.
    static func of(_ playlist: String?, _ items: [Item]) -> PieceStack {
        items.reduce(PieceStack()) { $0.putting($1) }.saved(as: playlist)
    }

    /// The pieces not here yet at the end, in their order; the stack is no playlist's then.
    func joining(_ others: [Item]) -> PieceStack {
        others.reduce(self) { $0.putting($1) }.saved(as: nil)
    }

    func saved(as playlist: String?) -> PieceStack {
        var next = self
        next.playlist = playlist
        return next
    }

    /// The change from `before` to `after` taken back. What was put on the stack since stays. Another order the change
    /// made (a move, a playlist in the stack's place) is taken back whole; else, or where pieces were taken off or moved since,
    /// the order stays as it is now: what the change put goes, what it took comes back at its place. A playlist the stack was made or saved as since stays the stack's.
    func undoing(from before: PieceStack, to after: PieceStack) -> PieceStack {
        let list = playlist == after.playlist ? before.playlist : playlist
        let isReordered = before.ids.filter(after.holds) != after.ids.filter(before.holds)
        if self == after || (isReordered && ids.filter(after.holds) == after.ids) {
            return items.filter { !after.holds($0.id) }.reduce(before) { $0.putting($1) }.saved(as: list)
        }
        let kept = removing(Set(after.ids).subtracting(before.ids))
        let taken = before.items.filter { !after.holds($0.id) }
        return taken.reduce(kept) { $0.putting($1, inOrderOf: before.ids) }.saved(as: list)
    }

    // MARK: - The library's

    /// The stack after the library read its folder: a piece known by another id before is under its id now; one whose file
    /// has another name has that one; one that came to this iPad has its file; one whose file cannot be read now stays. A
    /// piece whose file has gone leaves the stack; one never here leaves it with the last playlist that holds it. On a stack
    /// the other iPads share either keeps its place, unseen: it may be there. A folder read empty changes nothing: it may not
    /// have been readable for a moment.
    func following(_ shelf: Shelf) -> PieceStack {
        guard !shelf.files.isEmpty else { return self }
        let fileOf = Dictionary(shelf.pieces.map { ($0.id, $0.file) }, uniquingKeysWith: { first, _ in first })
        let idIn = Dictionary(shelf.pieces.map { ($0.file, $0.id) }, uniquingKeysWith: { first, _ in first })
        let idNow = Dictionary(shelf.pieces.flatMap { piece in piece.formerIds.map { ($0, piece.id) } }, uniquingKeysWith: { first, _ in first })
        let kept = items.compactMap { item -> Item? in
            let id = fileOf[item.id] == nil ? idNow[item.id] ?? item.id : item.id
            if let file = item.file, shelf.files.contains(file), idIn[file] == nil || idIn[file] == id { return Item(id: id, file: file) }
            if let file = fileOf[id] { return Item(id: id, file: file) }
            return shelf.isShared || (item.file == nil && shelf.onPlaylists?.contains(id) ?? true) ? Item(id: id) : nil
        }
        guard !kept.isEmpty else { return PieceStack() }
        return kept.reduce(PieceStack()) { $0.putting($1) }.saved(as: playlist)
    }

    // MARK: - Beside a playlist

    /// Whether a playlist of `pieces` is this stack: the same pieces in the same order, of those on this iPad (`here`).
    func isSame(as pieces: [String], here: Set<String>) -> Bool {
        pieces.filter(here.contains) == ids.filter(here.contains)
    }

    /// The pieces of a playlist updated to this stack. One it holds that is not on this iPad stays on it, at its place: the
    /// musician does not see it here and did not take it off.
    func updating(_ pieces: [String], here: Set<String>) -> [String] {
        pieces.filter { !here.contains($0) }.reduce(self) { $0.putting(Item(id: $1), inOrderOf: pieces) }.ids
    }
}
