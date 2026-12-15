import Combine
import SwiftUI

/// What the library of «Полка» shows now (brief 4.1.2–4.1.6, 6.8.2; canvas B-12, B-58–B-60, B-143, P-05): the section
/// chosen in its column («Недавние», or the pieces, all or narrowed to a tag or a playlist), the list made for the
/// library's query, and the groups folded. The query itself (search, filters, order) is the library's model's
/// (`LibraryModel.query`), the one owner; this only writes it as a section is chosen. The list is made off the main
/// thread for each change of the query or the pieces, the one before cancelled, and timed per key
/// (`PolkaSpeed.librarySearch`), so typing never waits on it (docs/performance.md: within 100 ms of each key).
@MainActor
final class PolkaLibraryBrowser: ObservableObject {
    enum Section: Equatable {
        case recent, pieces
    }

    /// The section chosen; «Недавние» at first, which shows the pieces instead while none has been opened.
    @Published var section = Section.recent
    @Published private(set) var list = PolkaLibraryList.empty
    /// The groups folded by the musician (brief 6.8.2, item 5), by their ids; every group shows unfolded at first.
    @Published var folded: Set<String> = []

    let library: LibraryModel
    private let locale: Locale
    private var listing: Task<Void, Never>?
    private var watching: AnyCancellable?

    init(library: LibraryModel) {
        self.library = library
        locale = Locale(identifier: library.language)
        watching = library.$query.combineLatest(library.$entries)
            .sink { [weak self] query, entries in self?.relist(entries, query) }
    }

    /// The list made again for the query and pieces given (the model's values as they change), off the main thread.
    private func relist(_ entries: [LibraryEntry], _ query: LibraryQuery) {
        listing?.cancel()
        let mark = PolkaSpeed.begin(PolkaSpeed.librarySearch)
        let locale = locale
        listing = Task { [weak self] in
            let made = await Task.detached(priority: .userInitiated) {
                PolkaLibraryList.of(entries, query, locale: locale, now: Date(), calendar: .current)
            }.value
            guard !Task.isCancelled, let self else {
                PolkaSpeed.end(PolkaSpeed.librarySearch, mark)
                return
            }
            list = made
            // The interval ends as the list is drawn, on the next turn of the main queue.
            DispatchQueue.main.async { PolkaSpeed.end(PolkaSpeed.librarySearch, mark) }
        }
    }

    // MARK: - The sections

    /// Whether «Недавние» shows: chosen, with a piece opened before.
    var recentShown: Bool {
        section == .recent && !library.continuing.isEmpty
    }

    func showRecent() {
        section = .recent
    }

    /// «Все пьесы»: the search and filters cleared, the order kept.
    func showAll() {
        section = .pieces
        library.query = library.query.cleared
    }

    /// A tag of the column: the pieces with it (canvas B-60, «Тег «барокко»»), the tag's filter set.
    func showTag(_ tag: String) {
        section = .pieces
        var query = library.query.cleared
        query.tag = tag
        library.query = query
    }

    /// A playlist of the column: the pieces on it, its filter set.
    func showPlaylist(_ name: String) {
        section = .pieces
        var query = library.query.cleared
        query.playlist = name
        library.query = query
    }

    /// Typed in the search from «Недавние»: the search runs over all the pieces (brief 6.8.2, item 2: «из любого вида»).
    func searched() {
        if section == .recent && !library.query.search.isEmpty { section = .pieces }
    }

    /// The section's one filter, when the pieces are narrowed to a tag or a playlist alone (the column marks it).
    var onlyTag: String? {
        let query = library.query
        guard !recentShown, query.search.isEmpty, query.composer == nil, query.playlist == nil, !query.withoutNotes else { return nil }
        return query.tag
    }

    var onlyPlaylist: String? {
        let query = library.query
        guard !recentShown, query.search.isEmpty, query.composer == nil, query.tag == nil, !query.withoutNotes else { return nil }
        return query.playlist
    }

    /// Whether a filter narrows the pieces (composer, tag, playlist or «Только PDF без нот»), for «Сбросить всё».
    var filtered: Bool {
        let query = library.query
        return query.composer != nil || query.tag != nil || query.playlist != nil || query.withoutNotes
    }

    /// The search and every filter cleared at once (brief 4.1.6: «сбросить всё разом»).
    func clearAll() {
        library.query = library.query.cleared
    }

    /// The filters cleared, the search kept: «Искать без фильтров» (canvas B-143).
    func clearFilters() {
        var query = library.query.cleared
        query.search = library.query.search
        library.query = query
    }

    func fold(_ group: PolkaLibraryList.Group) {
        if folded.contains(group.id) { folded.remove(group.id) } else { folded.insert(group.id) }
    }
}
