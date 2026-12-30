import Foundation

/// A saved selection of the library («Сохранённый отбор», brief 6.8.2 item 7; canvas L2-07): a search and its filters kept by
/// name, which lists again whatever pieces they find now, so it updates itself. Kept on this iPad with the library's view
/// states (`UserDefaults`), the order of the column the order they were saved in.
struct PolkaLibrarySelection: Codable, Equatable, Identifiable, Sendable {
    let name: String
    var search = ""
    var composer: String?
    var tag: String?
    var playlist: String?
    var material: LibraryMaterial?

    var id: String { name }

    /// The selection of what `query` searches and filters (its order is the list's, not the selection's).
    init(name: String, query: LibraryQuery) {
        self.name = name
        search = query.search.trimmingCharacters(in: .whitespacesAndNewlines)
        composer = query.composer
        tag = query.tag
        playlist = query.playlist
        material = query.material
    }

    /// The query it lists, in the order given.
    func query(sort: LibrarySort) -> LibraryQuery {
        LibraryQuery(search: search, sort: sort, composer: composer, tag: tag, playlist: playlist, material: material)
    }

    /// Whether `query` searches and filters as it does.
    func lists(_ query: LibraryQuery) -> Bool {
        self == PolkaLibrarySelection(name: name, query: query)
    }
}

extension PolkaLibrarySelection {
    /// What a build before 1.31 kept in place of `material`.
    private enum FormerKeys: String, CodingKey { case withoutNotes }

    init(from decoder: Decoder) throws {
        let kept = try decoder.container(keyedBy: CodingKeys.self)
        name = try kept.decode(String.self, forKey: .name)
        search = try kept.decode(String.self, forKey: .search)
        composer = try kept.decodeIfPresent(String.self, forKey: .composer)
        tag = try kept.decodeIfPresent(String.self, forKey: .tag)
        playlist = try kept.decodeIfPresent(String.self, forKey: .playlist)
        material = try kept.decodeIfPresent(LibraryMaterial.self, forKey: .material)
        let former = try decoder.container(keyedBy: FormerKeys.self)
        if try former.decodeIfPresent(Bool.self, forKey: .withoutNotes) == true { material = .onlyPdf }
    }
}

/// The saved selections on this iPad, and the rules of saving one.
enum PolkaLibrarySelections {
    static let key = "motiff.polka.selections"

    static func read(_ defaults: UserDefaults = .standard) -> [PolkaLibrarySelection] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([PolkaLibrarySelection].self, from: data)) ?? []
    }

    static func write(_ selections: [PolkaLibrarySelection], _ defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(selections) else { return }
        defaults.set(data, forKey: key)
    }

    /// The selections with `query` saved as `name` (cleaned): one of that name, whatever its letter case, takes the new
    /// search and filters in its place; else it comes last. Nothing to name, or a query that neither searches nor filters,
    /// saves nothing.
    static func saving(_ name: String, _ query: LibraryQuery, in selections: [PolkaLibrarySelection]) -> [PolkaLibrarySelection] {
        guard let clean = LibraryShelf.clean(name), query.narrows else { return selections }
        let saved = PolkaLibrarySelection(name: clean, query: query)
        var list = selections
        if let at = list.firstIndex(where: { $0.name.caseInsensitiveCompare(clean) == .orderedSame }) {
            list[at] = saved
        } else {
            list.append(saved)
        }
        return list
    }
}
