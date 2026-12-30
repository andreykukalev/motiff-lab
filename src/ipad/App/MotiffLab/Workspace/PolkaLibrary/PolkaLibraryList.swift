import Foundation

/// What the library of «Полка» lists for a query (brief 4.1.4–4.1.6, 6.8.2; kit rules, «Библиотека: плотный список»;
/// canvas L2-01…L2-05, IN-42, B-59, B-143): the pieces the search and the filters find, by title in one sheet, by
/// composer under the composer with the pieces without one last (from `LibraryShelf.groupsFrom` pieces found, fewer in
/// one sheet), by the date opened under «сегодня», «на этой неделе», «раньше»; the pieces opened last under the same
/// three (`recent`); a playlist's in its own order until another is chosen, and what a search finds in one sheet, the titles that
/// begin with it first (`LibrarySearch.ranked`); the letters at the list's edge, and how many the search finds without the filters, for the empty
/// result. Pure, off the main thread: the search's rules are the kept shelf's (`LibraryShelf.apply`: every word of the
/// query in the title, composer, tags or playlists, whatever the letter case and the accents, «е» finding «ё»), over the
/// folded text each line keeps (`LibraryEntry.folded`). No words here: the screen names the groups.
struct PolkaLibraryList: Equatable, Sendable {
    /// When a piece was opened, for the order by date (brief 6.8.2, item 5).
    enum When: String, Equatable, Sendable {
        case today, week, earlier
    }

    /// What a group gathers.
    enum Kind: Equatable, Sendable {
        /// One composer; nil for the pieces without one.
        case composer(String?)
        case when(When)
        /// By title, or fewer pieces than `LibraryShelf.groupsFrom` by composer: one sheet without a heading.
        case all
    }

    struct Group: Identifiable, Equatable, Sendable {
        let kind: Kind
        let pieces: [LibraryEntry]

        var id: String {
            switch kind {
            case .composer(let name): "composer:" + (name ?? "")
            case .when(let when): "when:" + when.rawValue
            case .all: "all"
            }
        }
    }

    /// Where the search's words were found in the pieces found (B-59: «Найдено по названию»), in this order.
    enum Field: String, CaseIterable, Equatable, Sendable {
        case title, composer, tags, playlists
    }

    struct Checked: Equatable, Sendable {
        let done: Int
        let all: Int
        var isAll: Bool { done == all }
    }

    /// A letter of the index at the list's edge (kit rules: «Буква В, 18 пьес»): the first piece under it and how many
    /// are. The letters of the alphabet that is not the interface's are one line, «A–Z».
    struct IndexLetter: Equatable, Sendable {
        let letter: String
        let first: URL
        var pieces: Int
    }

    /// The letter touched or stepped to (E-polka-library-4): current at once, and while the list stands where the step
    /// left it, since near the list's end the list cannot bring its first piece to the top; scrolled on from there, the
    /// piece at the top decides again.
    struct SteppedLetter: Equatable {
        let letter: IndexLetter
        /// The piece at the top when the step was made, and the one the step brought there.
        private let from: URL?
        private var landed: URL?

        init(_ letter: IndexLetter, top: URL?) {
            self.letter = letter
            from = top
        }

        /// `top` is now the piece at the list's top: whether the letter stays current.
        mutating func stays(top: URL?) -> Bool {
            if landed == nil, top != from { landed = top }
            return top == landed ?? from
        }
    }

    let groups: [Group]
    /// The search's words, folded as the search folds them: the row marks them in its title and composer (B-59).
    var searched: [String] = []
    /// The fields the words were found in, over all the pieces found.
    var matchedBy: [Field] = []
    /// The pieces found, and all the library's.
    let found: Int
    let total: Int
    /// While a filter narrows and nothing is found: how many the search alone finds (B-143, «без него нашлась 1 пьеса»).
    let withoutFilters: Int?
    /// Narrowed to PDFs without notes: of those the rest of the query finds, how many are checked (`PdfMarks.isChecked`).
    var checked: Checked?
    /// Nothing is found, and nothing can come yet from a PDF still to be checked (E-polka-library-22).
    var isEmptyForGood: Bool { found == 0 && checked?.isAll != false }
    /// The index at the list's edge, in the list's order; empty where the list has none (`letters(of:)`).
    var index: [IndexLetter] = [] // E-polka-library-3
    /// The place in `index` each piece is under.
    private var letterOf: [URL: Int] = [:]

    init(groups: [Group], found: Int, total: Int, withoutFilters: Int?) {
        self.groups = groups
        self.found = found
        self.total = total
        self.withoutFilters = withoutFilters
    }

    static let empty = PolkaLibraryList(groups: [], found: 0, total: 0, withoutFilters: nil)

    /// The list for `query` (its search, filters and order; always from A, or the last opened first) over `entries`,
    /// `pdfs` being the checks of their PDFs and `playlists` the library's, for a playlist's own order.
    static func of(_ entries: [LibraryEntry], _ query: LibraryQuery, pdfs: PdfMarks = PdfMarks(), playlists: [ShelfPlaylist] = [],
                   locale: Locale, now: Date, calendar: Calendar) -> PolkaLibraryList {
        var asked = query
        asked.ascending = true
        var found = LibraryShelf.apply(entries, asked, pdfs: pdfs, locale: locale)
        if asked.order == .own, let playlist = playlists.first(where: { LibraryShelf.same(asked.playlist, $0.name) }) {
            found = LibraryShelf.pieces(on: LibraryGroup.of(playlist, entries), found, own: true)
        }
        let words = Self.words(asked.search)
        let groups = words.isEmpty
            ? Self.groups(found, by: asked.order, locale: locale, now: now, calendar: calendar) : one(LibrarySearch.ranked(found, words))
        let filtered = asked.composer != nil || asked.tag != nil || asked.playlist != nil || asked.material != nil
        let searchAlone = found.isEmpty && filtered
            ? LibraryShelf.apply(entries, LibraryQuery(search: asked.search), locale: locale).count
            : nil
        var list = PolkaLibraryList(groups: groups, found: found.count, total: entries.count, withoutFilters: searchAlone)
        list.searched = words
        list.matchedBy = Self.matchedBy(found, list.searched)
        if asked.material?.isOfPdfsAlone == true {
            asked.material = .onlyPdf
            let alone = LibraryShelf.apply(entries, asked, locale: locale)
            list.checked = Checked(done: alone.filter(pdfs.isChecked).count, all: alone.count)
        }
        if words.isEmpty, found.count >= LibraryShelf.groupsFrom, asked.order == .title || asked.order == .composer {
            list.letter(groups.flatMap(\.pieces), by: asked.order, language: locale.language.languageCode?.identifier ?? "")
        }
        return list
    }

    /// «Недавние» (canvas IN-42): the pieces opened last, each under when it was opened on this iPad.
    static func recent(_ items: [RecentItem], now: Date, calendar: Calendar) -> PolkaLibraryList {
        PolkaLibraryList(groups: byWhen(items.map { ($0.entry, $0.opened) }, now: now, calendar: calendar),
                         found: items.count, total: items.count, withoutFilters: nil)
    }

    /// The pieces found, in the order asked for, under its groups.
    private static func groups(_ found: [LibraryEntry], by order: LibrarySort, locale: Locale, now: Date, calendar: Calendar) -> [Group] {
        switch order {
        case .recent:
            return byWhen(found.map { ($0, $0.modified) }, now: now, calendar: calendar)
        case .composer:
            let composers = LibraryShelf.byComposer(found, locale: locale)
            return found.count < LibraryShelf.groupsFrom // E-polka-library-2
                ? one(composers.flatMap(\.pieces))
                : composers.map { Group(kind: .composer($0.composer), pieces: $0.pieces) }
        case .title, .own:
            return one(found)
        }
    }

    private static func one(_ pieces: [LibraryEntry]) -> [Group] {
        pieces.isEmpty ? [] : [Group(kind: .all, pieces: pieces)]
    }

    /// The query's words as the kept search splits and folds them (`LibraryShelf.apply`).
    static func words(_ search: String) -> [String] {
        LibraryShelf.words(search)
    }

    /// The fields in which a word of the search is found in at least one of the pieces found.
    static func matchedBy(_ found: [LibraryEntry], _ words: [String]) -> [Field] {
        guard !words.isEmpty else { return [] }
        var fields = Set<Field>()
        for entry in found where fields.count < Field.allCases.count {
            for field in Field.allCases where !fields.contains(field) {
                let folded = LibraryShelf.fold(text(of: entry, field))
                if words.contains(where: folded.contains) { fields.insert(field) }
            }
        }
        return Field.allCases.filter(fields.contains)
    }

    private static func text(of entry: LibraryEntry, _ field: Field) -> String {
        switch field {
        case .title: entry.title
        case .composer: entry.composer ?? ""
        case .tags: entry.tags.joined(separator: "\n")
        case .playlists: entry.playlists.joined(separator: "\n")
        }
    }

    /// Where the folded `words` stand in `text`, whatever its letter case and accents («е» marks «ё»), for the band.
    static func marks(in text: String, _ words: [String]) -> [Range<String.Index>] {
        var ranges: [Range<String.Index>] = []
        for word in words where !word.isEmpty {
            var from = text.startIndex
            while from < text.endIndex,
                  let found = text.range(of: word, options: [.caseInsensitive, .diacriticInsensitive], range: from..<text.endIndex) {
                ranges.append(found)
                from = found.upperBound
            }
        }
        return ranges
    }

    /// Sets the index and the letter of each of `pieces`, in the order shown: the titles' initials, or by composer the
    /// initials of the composers' surnames, which the list is sorted by (`LibraryShelf.surname`); the pieces without a
    /// composer have none.
    private mutating func letter(_ pieces: [LibraryEntry], by sort: LibrarySort, language: String) {
        for piece in pieces {
            let initial = sort == .composer
                ? piece.composer.flatMap { LibraryShelf.fold(LibraryShelf.surname($0)).first.map { String($0).uppercased() } }
                : piece.initial
            guard let initial else { continue }
            let line = LibraryShelf.indexLine(initial, language: language)
            let at = index.lastIndex { $0.letter == line } ?? index.count
            if at == index.count { index.append(IndexLetter(letter: line, first: piece.url, pieces: 0)) }
            index[at].pieces += 1
            letterOf[piece.url] = at
        }
    }

    /// The letter of the piece at the list's top, which the index marks; the first one before the list has scrolled, nil
    /// among the pieces without a letter.
    func indexLetter(top: URL?) -> IndexLetter? {
        guard let top else { return index.first }
        return letterOf[top].map { index[$0] }
    }

    /// How many of the pieces have the tag, whatever its letter case (the column's count, B-61's suggestions).
    static func tagged(_ tag: String, in entries: [LibraryEntry]) -> Int {
        PolkaLibraryTagEdit.pieces(with: tag, in: entries).count
    }

    /// The pieces opened today, this week before today, and earlier, each the last opened first; an empty group left out.
    private static func byWhen(_ pieces: [(entry: LibraryEntry, opened: Date)], now: Date, calendar: Calendar) -> [Group] {
        func when(_ date: Date) -> When {
            if calendar.isDate(date, inSameDayAs: now) { return .today }
            return calendar.isDate(date, equalTo: now, toGranularity: .weekOfYear) ? .week : .earlier
        }
        let sorted = pieces.sorted { $0.opened > $1.opened }
        return [When.today, .week, .earlier].compactMap { bucket in
            let inIt = sorted.filter { when($0.opened) == bucket }.map(\.entry)
            return inIt.isEmpty ? nil : Group(kind: .when(bucket), pieces: inIt)
        }
    }
}
