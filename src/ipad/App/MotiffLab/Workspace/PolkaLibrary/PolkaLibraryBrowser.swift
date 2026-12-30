import Combine
import SwiftUI

/// What the library of «Полка» shows now (brief 4.1.2–4.1.6, 6.8.2; canvas B-12, B-58–B-60, B-143, P-05, T-03): the section
/// chosen in its column («Недавние», «Стопка», the pieces, all or narrowed to a tag or a playlist, «Классика», «Метки приёмов» or
/// «Мои наблюдения»), the list made for the library's query, and the piece opened last. The query itself (search, filters, order) is the library's model's
/// (`LibraryModel.query`), the one owner; this only writes it as a section is chosen. The list is made off the main
/// thread for each change of the query or the pieces, the one before cancelled, and timed per key
/// (`PolkaSpeed.librarySearch`), so typing never waits on it (docs/performance.md: within 100 ms of each key); with it,
/// how many pieces each saved selection finds now. It also owns the saved selections (`PolkaLibrarySelections`) and the
/// pieces chosen with «Выбрать» (brief 6.8.2 items 7, 8).
@MainActor
final class PolkaLibraryBrowser: ObservableObject {
    enum Section: Equatable {
        case recent, pieces
        /// «Стопка»: the pieces worked on now (PolkaLibraryStackSection).
        case stack
        /// «Классика»: the pieces the app carries (PolkaLibraryStarters).
        case classics
        /// «Метки приёмов»: the labels and the places of the one chosen (PolkaLibraryLabels).
        case labels
        /// «Мои наблюдения» (PolkaLibraryObservations).
        case observations
    }

    /// The section chosen; «Недавние» at first, which shows the pieces instead while none has been opened.
    @Published var section = Section.recent
    /// The label chosen in «Метки приёмов» and the order its places are listed in; nil shows the first label.
    @Published var label: String?
    @Published var labelOrder = LabelOrder.pieces
    @Published private(set) var list = PolkaLibraryList.empty
    /// The saved selections, in the column's order, and how many pieces each finds now, by name.
    @Published private(set) var selections: [PolkaLibrarySelection]
    @Published private(set) var selectionCounts: [String: Int] = [:]
    /// The pieces ticked while «Выбрать» is on; nil while it is off.
    @Published private(set) var chosen: Set<URL>?
    /// The file of the piece opened last since the app started, which the library marks «Открыта» until another is opened.
    @Published private(set) var open: URL?

    let library: LibraryModel
    /// The checks of the PDFs without notes, by which the list and the saved selections find those the iPad reads.
    let checks: PdfChecks
    /// The notes being read from PDFs, which go on while their pieces are left.
    let readings: PdfNotesReadings
    /// The pieces the list «iPad прочитает ноты» has shown since it was chosen: one read meanwhile, or that came to no notes,
    /// keeps its place until the list is chosen anew (#1429).
    private var stays: Set<URL> = []
    private let defaults: UserDefaults
    private var listing: Task<Void, Never>?
    private var watching: Set<AnyCancellable> = []

    init(library: LibraryModel, defaults: UserDefaults = .standard, checksFile: PdfCheckFile = .standard) {
        self.library = library
        checks = PdfChecks(library: library, file: checksFile)
        readings = PdfNotesReadings(library: library, checks: checks)
        self.defaults = defaults
        selections = PolkaLibrarySelections.read(defaults)
        library.$query.combineLatest(library.$entries, $selections)
            .sink { [weak self] query, entries, selections in self?.relist(entries, query, selections) }
            .store(in: &watching)
        // A PDF just checked takes its place in the list; at most once a second while many are.
        checks.$marks.dropFirst().throttle(for: .seconds(1), scheduler: DispatchQueue.main, latest: true).sink { [weak self] marks in
            guard let self, ([library.query.material] + selections.map(\.material)).contains(where: { $0?.isOfPdfsAlone == true }) else { return }
            relist(library.entries, library.query, selections, marks)
        }.store(in: &watching)
        library.$piece.compactMap { $0?.file }.removeDuplicates().sink { [weak self] file in self?.open = file }.store(in: &watching)
    }

    /// The list made again for the query and pieces given (the model's values as they change), off the main thread.
    private func relist(_ entries: [LibraryEntry], _ query: LibraryQuery, _ selections: [PolkaLibrarySelection], _ marks: PdfMarks? = nil) {
        listing?.cancel()
        let pdfs = marks ?? checks.marks
        stays = query.material == .readable ? stays.union(entries.filter { pdfs.holds(.readable, $0) }.map(\.url)) : []
        var listed = pdfs
        listed.staying = stays
        let mark = PolkaSpeed.begin(PolkaSpeed.librarySearch)
        let locale = Locale(identifier: library.language), playlists = library.shelfPlaylists
        listing = Task { [weak self, listed] in
            let (made, counts) = await Task.detached(priority: .userInitiated) {
                let list = PolkaLibraryList.of(entries, query, pdfs: listed, playlists: playlists, locale: locale, now: Date(), calendar: .current)
                let counts = Dictionary(selections.map { ($0.name, LibraryShelf.apply(entries, $0.query(sort: .title), pdfs: pdfs, locale: locale).count) },
                                        uniquingKeysWith: { first, _ in first })
                return (list, counts)
            }.value
            guard !Task.isCancelled, let self else {
                PolkaSpeed.end(PolkaSpeed.librarySearch, mark)
                return
            }
            list = made
            selectionCounts = counts
            // The interval ends as the list is drawn, on the next turn of the main queue.
            DispatchQueue.main.async { PolkaSpeed.end(PolkaSpeed.librarySearch, mark) }
        }
    }

    // MARK: - The sections

    /// Whether «Недавние» shows: chosen, with a piece opened before.
    var recentShown: Bool {
        section == .recent && !library.recentItems.isEmpty
    }

    func showRecent() {
        section = .recent
        chosen = nil
    }

    /// Whether «Стопка» shows; an empty library has its first page there.
    var stackShown: Bool { section == .stack && !library.entries.isEmpty }

    func showStack() {
        section = .stack
        chosen = nil
        library.query = library.query.cleared
    }

    /// Whether «Классика» shows.
    var classicsShown: Bool { section == .classics }

    func showClassics() {
        section = .classics
        chosen = nil
    }

    /// Whether «Метки приёмов» shows.
    var labelsShown: Bool { section == .labels }

    /// «Метки приёмов», with `label` chosen in it where one is given («Все места «…»», «К списку»).
    func showLabels(_ label: String? = nil) {
        section = .labels
        chosen = nil
        if let label { self.label = label }
    }

    /// Whether «Мои наблюдения» shows.
    var observationsShown: Bool { section == .observations }

    func showObservations() {
        section = .observations
        chosen = nil
    }

    /// Whether the rows offer «Прочитать ноты» (canvas L2-09): in the list «iPad прочитает ноты».
    var offersReading: Bool { listsPieces && !recentShown && library.query.material == .readable }

    /// Whether the list is of the library's pieces: «Недавние» or the pieces, whose count and filters stand over it.
    var listsPieces: Bool { section == .recent || section == .pieces || (section == .stack && !stackShown) }

    /// Whether the search stands over what is shown: over the pieces, and over «Стопка» and «Классика», from which it finds them.
    var searches: Bool { listsPieces || stackShown || classicsShown }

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

    /// Typed in the search from «Недавние», «Стопка» or «Классика»: the search runs over all the pieces (brief 6.8.2, item 2: «из любого вида»).
    func searched() {
        if section != .pieces && searches && !library.query.search.isEmpty { section = .pieces }
    }

    /// Enter in the search: the first piece it finds, once the list is made for what is typed; none while pieces are chosen.
    func firstFound() async -> LibraryEntry? {
        await listing?.value
        guard chosen == nil, section == .pieces, !list.searched.isEmpty, list.searched == LibraryShelf.words(library.query.search) else { return nil }
        return list.groups.first?.pieces.first
    }

    /// The section's one filter, when the pieces are narrowed to a tag or a playlist alone (the column marks it).
    var onlyTag: String? {
        let query = library.query
        guard !recentShown, listsPieces, shownSelection == nil, query.search.isEmpty, query.composer == nil, query.playlist == nil,
              query.material == nil else { return nil }
        return query.tag
    }

    var onlyPlaylist: String? {
        let query = library.query
        guard !recentShown, listsPieces, shownSelection == nil, query.search.isEmpty, query.composer == nil, query.tag == nil,
              query.material == nil else { return nil }
        return query.playlist
    }

    /// The playlist the title names.
    var shownPlaylist: ShelfPlaylist? {
        onlyPlaylist.flatMap { name in library.shelfPlaylists.first { LibraryShelf.same(name, $0.name) } }
    }

    /// Whether «Все пьесы» shows, narrowed to no section of its own (the column marks it).
    var allShown: Bool { listsPieces && !recentShown && onlyTag == nil && onlyPlaylist == nil && shownSelection == nil }

    /// Whether a filter narrows the pieces (composer, tag, playlist or what the pieces hold), for «Отбор» (L2-04).
    var filtered: Bool {
        let query = library.query
        return query.composer != nil || query.tag != nil || query.playlist != nil || query.material != nil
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

    /// The count beside the section's title: the pieces opened last; the pieces of a saved selection, a tag or a playlist
    /// the title names, as the column counts them (S5 of the 1.22 screen check: the title said the library's 3 of a
    /// selection of 1; canvas B-60); else the library's, and none while nothing is found (B-143).
    var shownCount: Int? {
        if recentShown { return library.recentItems.count }
        if classicsShown { return StarterPieces.all.count }
        if findsNothing { return nil }
        return shownSelection != nil || namesOneFilter ? list.found : list.total
    }

    /// Whether the title names the one filter there is, a tag or a playlist.
    private var namesOneFilter: Bool { onlyTag != nil || onlyPlaylist != nil }

    /// Whether «ничего не нашлось» stands in the list's place (B-143): not while PDFs still being checked may be found.
    var findsNothing: Bool { library.query.narrows && list.isEmptyForGood }

    /// Whether the line of what is found stands over the pieces (B-59): while the search or a filter narrows them; not under
    /// a title that says it all (B-60), nor over «ничего не нашлось», which has its own way out.
    var tellsFound: Bool {
        library.query.narrows && !findsNothing && !namesOneFilter
    }

    // MARK: - Saved selections

    /// The saved selection whose search and filters are the library's now (the column marks it, the title names it).
    var shownSelection: PolkaLibrarySelection? {
        guard !recentShown, listsPieces else { return nil }
        return selections.first { $0.lists(library.query) }
    }

    /// «Сохранить отбор»: the search and filters now kept as `name` (one of that name takes them), written on the iPad.
    func saveSelection(_ name: String) {
        selections = PolkaLibrarySelections.saving(name, library.query, in: selections)
        PolkaLibrarySelections.write(selections, defaults)
    }

    /// A selection of the column: its search and filters set, the order kept.
    func showSelection(_ selection: PolkaLibrarySelection) {
        section = .pieces
        stays = []
        library.query = selection.query(sort: library.query.sort)
    }

    /// «Удалить отбор»: the selection goes; the pieces it found stay.
    func deleteSelection(_ selection: PolkaLibrarySelection) {
        selections.removeAll { $0.name == selection.name }
        PolkaLibrarySelections.write(selections, defaults)
    }

    // MARK: - Choosing several pieces

    /// «Выбрать»: on with none ticked, or off.
    func choose(_ on: Bool) {
        chosen = on ? [] : nil
    }

    /// A piece ticked, or unticked, while «Выбрать» is on.
    func tick(_ entry: LibraryEntry) {
        guard var ticked = chosen else { return }
        if ticked.contains(entry.url) { ticked.remove(entry.url) } else { ticked.insert(entry.url) }
        chosen = ticked
    }

    /// The pieces ticked that are still in the library, in its order (one ticked stays ticked while a search hides it).
    var chosenPieces: [URL] {
        guard let chosen else { return [] }
        return library.entries.map(\.url).filter(chosen.contains)
    }

    /// Those as the list shows them from top to bottom, then the ones a search hides, for the stack.
    var chosenInOrder: [LibraryEntry] {
        guard let chosen else { return [] }
        let shown = list.groups.flatMap(\.pieces).filter { chosen.contains($0.url) }
        let there = Set(shown.map(\.url))
        return shown + library.entries.filter { chosen.contains($0.url) && !there.contains($0.url) }
    }
}
