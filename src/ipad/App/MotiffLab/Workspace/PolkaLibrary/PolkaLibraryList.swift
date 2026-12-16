import Foundation

/// What the library of «Полка» lists for a query (brief 4.1.4–4.1.6, 6.8.2; canvas B-58, B-59, B-60, B-143): the pieces
/// the search and the filters find, in groups by the order chosen (by title under their letter, by composer under the
/// composer with the pieces without one last, by the date opened under «сегодня», «на этой неделе», «раньше»), and how
/// many the search finds without the filters, for the empty result. Pure, off the main thread: the search's rules are the
/// kept shelf's (`LibraryShelf.apply`: every word of the query in the title, composer, tags or playlists, whatever the
/// letter case and the accents, «е» finding «ё»), over the folded text each line keeps (`LibraryEntry.folded`). No words
/// here: the screen names the groups.
struct PolkaLibraryList: Equatable, Sendable {
    /// When a piece was opened, for the order by date (brief 6.8.2, item 5).
    enum When: String, Equatable, Sendable {
        case today, week, earlier
    }

    /// What a group gathers.
    enum Kind: Equatable, Sendable {
        /// The first letter of the titles, folded and in capitals.
        case letter(String)
        /// One composer; nil for the pieces without one.
        case composer(String?)
        case when(When)
    }

    struct Group: Identifiable, Equatable, Sendable {
        let kind: Kind
        let pieces: [LibraryEntry]

        var id: String {
            switch kind {
            case .letter(let letter): "letter:" + letter
            case .composer(let name): "composer:" + (name ?? "")
            case .when(let when): "when:" + when.rawValue
            }
        }
    }

    /// Where the search's words were found in the pieces found (B-59: «Найдено по названию»), in this order.
    enum Field: String, CaseIterable, Equatable, Sendable {
        case title, composer, tags, playlists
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

    static let empty = PolkaLibraryList(groups: [], found: 0, total: 0, withoutFilters: nil)

    /// The list for `query` (its search, filters and order; always from A, or the last opened first) over `entries`.
    static func of(_ entries: [LibraryEntry], _ query: LibraryQuery, locale: Locale, now: Date, calendar: Calendar) -> PolkaLibraryList {
        var asked = query
        asked.ascending = true
        let found = LibraryShelf.apply(entries, asked, locale: locale)
        let groups: [Group]
        switch asked.sort {
        case .composer:
            groups = LibraryShelf.byComposer(found, locale: locale).map { Group(kind: .composer($0.composer), pieces: $0.pieces) }
        case .recent:
            groups = byWhen(found, now: now, calendar: calendar)
        case .title, .own:
            groups = byLetter(found)
        }
        let filtered = asked.composer != nil || asked.tag != nil || asked.playlist != nil || asked.withoutNotes
        let searchAlone = found.isEmpty && filtered
            ? LibraryShelf.apply(entries, LibraryQuery(search: asked.search), locale: locale).count
            : nil
        var list = PolkaLibraryList(groups: groups, found: found.count, total: entries.count, withoutFilters: searchAlone)
        list.searched = Self.words(asked.search)
        list.matchedBy = Self.matchedBy(found, list.searched)
        return list
    }

    /// The query's words as the kept search splits and folds them (`LibraryShelf.apply`).
    static func words(_ search: String) -> [String] {
        LibraryShelf.fold(search).split(whereSeparator: \.isWhitespace).map(String.init)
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

    /// The groups' letters, in order, for the index at the list's edge.
    var letters: [String] {
        groups.compactMap { group in
            if case .letter(let letter) = group.kind { return letter }
            return nil
        }
    }

    /// How many of the pieces have the tag, whatever its letter case (the column's count, B-61's suggestions).
    static func tagged(_ tag: String, in entries: [LibraryEntry]) -> Int {
        PolkaLibraryTagEdit.pieces(with: tag, in: entries).count
    }

    /// The pieces in a row, in the order shown.
    private static func byLetter(_ pieces: [LibraryEntry]) -> [Group] {
        var groups: [Group] = []
        var run: [LibraryEntry] = []
        for piece in pieces {
            if let first = run.first, first.initial != piece.initial {
                groups.append(Group(kind: .letter(first.initial), pieces: run))
                run = []
            }
            run.append(piece)
        }
        if let first = run.first { groups.append(Group(kind: .letter(first.initial), pieces: run)) }
        return groups
    }

    /// The pieces opened today, this week before today, and earlier, each the last opened first; an empty group left out.
    private static func byWhen(_ pieces: [LibraryEntry], now: Date, calendar: Calendar) -> [Group] {
        func when(_ date: Date) -> When {
            if calendar.isDate(date, inSameDayAs: now) { return .today }
            return calendar.isDate(date, equalTo: now, toGranularity: .weekOfYear) ? .week : .earlier
        }
        let sorted = pieces.sorted { $0.modified > $1.modified }
        return [When.today, .week, .earlier].compactMap { bucket in
            let inIt = sorted.filter { when($0.modified) == bucket }
            return inIt.isEmpty ? nil : Group(kind: .when(bucket), pieces: inIt)
        }
    }
}
