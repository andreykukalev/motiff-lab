import Foundation

// The bookmarks' models (categories, a bookmark, the shelf the Contents list), cut from Bookmarks.swift in v1.15; the
// Contents' views and controller stay there.

/// A category of bookmarks (facade `bookmarks`): Practise, Performance, Structure, Teacher or the player's own, named in
/// the piece's language, with its ink.
struct BookmarkCategory: Identifiable, Equatable, Sendable {
    var id: String
    var name: String
    /// "graphite", "carmine", "forest", "ochre" or "amber".
    var ink: String
    var builtIn: Bool
}

/// A place the musician put in the bookmarks (0018 section 5): its title, its category, where it is, and how many ideas
/// were kept about passages inside it. The categories are not shown (2.0), but every bookmark keeps its own.
struct Bookmark: Identifiable, Equatable, Sendable {
    var id: String
    var title: String
    /// The title is the musician's own name for it, not the bars music-core writes where there is none.
    var named: Bool
    var category: String
    var onset: Double
    var end: Double
    var firstBar: Int
    var lastBar: Int
    /// Where it is, as VoiceOver says it: «с такта 4, доли 3, по такт 8».
    var addressSpoken: String
    var ideas: Int

    /// What a touch of it takes in work: all of it, or its first bars where it is longer than a place may be (an older piece's section).
    var ticks: Range<Double>

    init?(answer: [String: Any]) {
        func number(_ value: Any?) -> Double? { (value as? NSNumber)?.doubleValue }
        let span = answer["span"] as? [String: Any]
        let bars = answer["bars"] as? [String: Any]
        guard let id = answer["id"] as? String, let onset = number(span?["onset"]), let end = number(span?["end"]) else { return nil }
        self.id = id
        title = answer["title"] as? String ?? ""
        named = answer["named"] as? Bool ?? false
        category = answer["category"] as? String ?? "practise"
        self.onset = onset
        self.end = end
        let taken = answer["selectable"] as? [String: Any]
        let start = number(taken?["onset"]) ?? onset
        ticks = start..<max(number(taken?["end"]) ?? end, start)
        firstBar = Int(number(bars?["first"]) ?? 0)
        lastBar = Int(number(bars?["last"]) ?? 0)
        addressSpoken = answer["addressSpoken"] as? String ?? ""
        ideas = Int(number(answer["ideas"]) ?? 0)
    }
}

/// A named place that is no own phrase as its name stands in the notes (kit rules, «Имя места»; #1433): its bookmark, what a touch
/// takes, the name and what VoiceOver says of it.
struct PlaceNameSign: Identifiable, Equatable {
    let id: String
    let place: Range<Double>
    let name: String
    let spoken: String

    /// The sign as the page takes it (`bookmarks`, Scripts/score/page-sign-marks.ts `PagePlaceName`).
    var fields: [String: Any] { ["onset": place.lowerBound, "end": place.upperBound, "name": name, "label": spoken] }
}

/// The piece's bookmarks and their categories, as music-core answers every bookmark call: the bookmarks in the player's
/// own order, the categories in theirs.
struct BookmarkShelf: Equatable, Sendable {
    static let structure = "structure"

    var categories: [BookmarkCategory]
    var bookmarks: [Bookmark]

    init?(answer: String) {
        guard let object = facadeObject(answer), object["error"] == nil,
              let categories = object["categories"] as? [[String: Any]],
              let bookmarks = object["bookmarks"] as? [[String: Any]]
        else { return nil }
        self.categories = categories.compactMap { category in
            guard let id = category["id"] as? String else { return nil }
            return BookmarkCategory(id: id, name: category["name"] as? String ?? id, ink: category["ink"] as? String ?? "graphite", builtIn: category["builtIn"] as? Bool ?? true)
        }
        self.bookmarks = bookmarks.compactMap(Bookmark.init(answer:))
    }

    /// The bookmarks by where they are in the piece.
    var inScoreOrder: [Bookmark] {
        bookmarks.sorted { $0.onset != $1.onset ? $0.onset < $1.onset : $0.end < $1.end }
    }

    /// The bookmarks exactly over `place`, a named one first: one, but in an older piece, where two could be filed apart.
    func bookmarks(over place: Range<Double>) -> [Bookmark] {
        let over = bookmarks.filter { $0.ticks == place }
        return over.filter(\.named) + over.filter { !$0.named }
    }

    func category(of bookmark: Bookmark) -> BookmarkCategory? {
        categories.first { $0.id == bookmark.category } ?? categories.first
    }
}
