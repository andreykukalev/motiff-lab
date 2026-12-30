import Combine
import Foundation

/// The bookmarks of the open piece (0018 section 5): music-core's calls that make, change and delete one, and the
/// piece's map they are filed by. Every change goes to music-core, which keeps the bookmarks with the piece (project file
/// version 12 on) and answers with all of them, so the brackets on the score always show what music-core holds.
@MainActor
final class ContentsController: ObservableObject {
    @Published private(set) var shelf: BookmarkShelf?
    /// The piece's map (`dna`, with its tempo), for the structure; nil until read.
    @Published private(set) var map: DnaMap?
    /// The bookmarks changed: the score draws their brackets again.
    var changed: (@MainActor (BookmarkShelf?) -> Void)?
    /// The piece's map read: its memo line is kept for the library's card.
    var mapRead: (@MainActor (DnaMap) -> Void)?

    private var piece: Int32?
    private var flipping = false

    func load(piece: Int32) async {
        self.piece = piece
        await call(.bookmarks, [:])
    }

    /// The flag of the shelf's place: a bookmark exactly over `place` where there is none, titled by its bars by music-core, else
    /// the one there is taken out. A press while the one before is not answered yet does nothing.
    func flip(_ place: ScoreSelection) async {
        guard !flipping else { return }
        flipping = true
        defer { flipping = false }
        if let kept = shelf?.bookmark(over: place) {
            await delete(kept.id)
        } else {
            let span: [String: Any] = ["onset": Int(place.onset), "end": Int(place.end)]
            await call(.bookmarkAdd, ["span": span, "now": Self.now()])
        }
    }

    /// A bookmark renamed (a blank title keeps the one it has) or moved to another category; true when music-core kept it.
    @discardableResult
    func change(_ id: String, title: String, category: String) async -> Bool {
        var request: [String: Any] = ["id": id, "category": category]
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty { request["title"] = title }
        return await call(.bookmarkChange, request)
    }

    @discardableResult
    func delete(_ id: String) async -> Bool {
        await call(.bookmarkRemove, ["id": id])
    }

    /// Add Structure bookmarks: one for each section of the form music-core found, "Section A′, bars 17–32", named and
    /// placed by it; answers how many were added, or nil with no piece open or when music-core refused.
    func addForm() async -> Int? {
        let before = shelf?.bookmarks.count ?? 0
        guard await call(.bookmarkForm, ["now": Self.now()]) else { return nil }
        return (shelf?.bookmarks.count ?? 0) - before
    }

    /// Whether the detected form can still be filed as Structure bookmarks: the piece has sections and none is filed yet.
    func canAddStructure(sections: Int) -> Bool {
        sections > 0 && !(shelf?.bookmarks.contains { $0.category == BookmarkShelf.structure } ?? false)
    }

    /// The sections of the form music-core finds in the piece, read from the one structure of the piece (#347), whatever
    /// level the brackets show.
    var sections: [FormSection] { map?.form ?? [] }

    /// The map of the piece and its tempo, read without changing the level the score shows.
    func loadMap() async {
        guard let piece else { return }
        map = await DnaMap.read(piece: piece)
        if let map { mapRead?(map) }
    }

    /// One call of music-core's on the piece's bookmarks; true when it answered with them, false with no piece open or
    /// when it refused (the bookmarks before it stay).
    @discardableResult
    private func call(_ name: PieceCore.Call, _ request: [String: Any]) async -> Bool {
        guard let piece else { return false }
        let body = facadeRequest(request)
        let answer = await MusicCore.run { PieceCore(piece: piece).send(name, body) }
        guard let read = BookmarkShelf(answer: answer) else { return false }
        shelf = read
        changed?(read)
        return true
    }

    private static func now() -> String {
        ISO8601DateFormatter().string(from: Date())
    }
}
