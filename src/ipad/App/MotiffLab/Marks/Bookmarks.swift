import Combine
import Foundation

/// The bookmarks of the open piece (0018 section 5; #1440): music-core's calls that make, name, take out and put back one.
/// music-core keeps them with the piece (project file version 12 on) and answers every call with all of them, so the flag on
/// the shelf, the signs in the notes and on the map and the list read one `shelf`. What the screen says of a change is
/// PolkaPieceBookmarks'.
@MainActor
final class ContentsController: ObservableObject {
    @Published private(set) var shelf: BookmarkShelf?
    /// The bookmarks are read or changed: the score draws their flags again.
    var changed: (@MainActor (BookmarkShelf) -> Void)?
    /// Where the bookmarks taken out last were, while `putBack` can still put them back.
    private(set) var takenFrom: Range<Double>?
    /// Those bookmarks whole, as music-core answered each: with its name, its category and its place in the order.
    private var taken: [[String: Any]] = []
    private var piece: Int32?

    func load(piece: Int32) async {
        self.piece = piece
        await reread()
    }

    /// The bookmarks read again, after what moves them with it: a phrase's boundary.
    func reread() async {
        await call(.bookmarks, [:])
    }

    /// A bookmark over `place`; with no name music-core titles it by its bars. One taken out from there is not put back any more.
    @discardableResult
    func add(_ place: Range<Double>, name: String = "") async -> Bool {
        var request: [String: Any] = ["span": ["onset": Int(place.lowerBound), "end": Int(place.upperBound)], "now": ISO8601DateFormatter().string(from: Date())]
        if !name.isEmpty { request["title"] = name }
        guard await call(.bookmarkAdd, request) != nil else { return false }
        if takenFrom == place { forgetTaken() }
        return true
    }

    /// A bookmark named `name`; "" takes its name away, and it goes by its bars.
    func rename(_ id: String, _ name: String) async -> Bool {
        await call(.bookmarkChange, ["id": id, "title": name]) != nil
    }

    /// `bookmarks`, all over one place, taken out, and kept for `putBack`; false where music-core refused every one.
    func remove(_ bookmarks: [Bookmark]) async -> Bool {
        let removed = await takeOut(bookmarks)
        guard let place = bookmarks.first, !removed.isEmpty else { return false }
        (taken, takenFrom) = (removed, place.ticks)
        return true
    }

    /// `bookmarks`, wherever they are, taken out for good: what `putBack` can put back stays as it was. False where music-core refused one.
    func drop(_ bookmarks: [Bookmark]) async -> Bool {
        await takeOut(bookmarks).count == bookmarks.count
    }

    /// What was taken out last put back as it was, once.
    func putBack() async {
        let bookmarks = taken
        forgetTaken()
        // The last one taken out first, so that each comes back to its own place in the order.
        for bookmark in bookmarks.reversed() { await call(.bookmarkAdd, ["restore": bookmark]) }
    }

    /// `bookmarks` taken out in music-core, as it answered each.
    private func takeOut(_ bookmarks: [Bookmark]) async -> [[String: Any]] {
        var removed: [[String: Any]] = []
        for bookmark in bookmarks {
            let answer = await call(.bookmarkRemove, ["id": bookmark.id])
            if let one = answer.flatMap(facadeObject)?["removed"] as? [String: Any] { removed.append(one) }
        }
        return removed
    }

    private func forgetTaken() {
        (taken, takenFrom) = ([], nil)
    }

    /// One call of music-core's on the piece's bookmarks, and its answer; nil with no piece open or when it refused (the
    /// bookmarks before it stay).
    @discardableResult
    private func call(_ name: PieceCore.Call, _ request: [String: Any]) async -> String? {
        guard let piece else { return nil }
        let body = facadeRequest(request)
        let answer = await MusicCore.run { PieceCore(piece: piece).send(name, body) }
        guard let read = BookmarkShelf(answer: answer) else { return nil }
        shelf = read
        changed?(read)
        return answer
    }
}
