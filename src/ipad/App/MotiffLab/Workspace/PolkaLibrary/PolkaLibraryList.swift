import Foundation

/// What the library of «Полка» lists for a query (brief 4.1.4–4.1.6, 6.8.2; canvas B-58, B-59, B-60, B-143, L2-01, L2-03):
/// the pieces the search and the filters find, in groups by the order chosen (by title under their letter, by composer
/// under the composer with the pieces without one last, by the date opened under «сегодня», «на этой неделе», «раньше»;
/// kit rules, «Библиотека: карточка пьесы»: letters and composers only from `LibraryShelf.groupsFrom` pieces found, fewer
/// in one list without a header, the dates at any count, Andrei's answer 10 of 17.12), the index at the list's edge, and how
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
        /// Fewer pieces than `LibraryShelf.groupsFrom` by title or composer: one list without a header (L2-03).
        case all
    }

    struct Group: Identifiable, Equatable, Sendable {
        let kind: Kind
        let pieces: [LibraryEntry]

        var id: String {
            switch kind {
            case .letter(let letter): "letter:" + letter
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

    /// A letter of the index at the list's edge (kit rules: «Буква В, 18 пьес»): the first group under it, by its id, and
    /// how many pieces the groups under it hold.
    struct IndexLetter: Equatable, Sendable {
        let letter: String
        let group: String
        let pieces: Int
    }

    /// The letter VoiceOver stepped to (E-polka-library-4): current at once, before the list has scrolled to it, and
    /// while its header is in view, since near the list's end the list cannot bring it to the top and the group there is
    /// an earlier one; once its header has been in view and leaves (the musician scrolled away), the headers decide again.
    struct SteppedLetter: Equatable {
        let letter: IndexLetter
        /// Whether its header has been in view since the step.
        private(set) var seen: Bool

        init(_ letter: IndexLetter, shown: Set<String>) {
            self.letter = letter
            seen = shown.contains(letter.group)
        }

        /// The headers in view changed to `shown`: whether the letter stays current.
        mutating func stays(shown: Set<String>) -> Bool {
            if shown.contains(letter.group) {
                seen = true
                return true
            }
            return !seen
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

    static let empty = PolkaLibraryList(groups: [], found: 0, total: 0, withoutFilters: nil)

    /// The list for `query` (its search, filters and order; always from A, or the last opened first) over `entries`.
    static func of(_ entries: [LibraryEntry], _ query: LibraryQuery, locale: Locale, now: Date, calendar: Calendar) -> PolkaLibraryList {
        var asked = query
        asked.ascending = true
        let found = LibraryShelf.apply(entries, asked, locale: locale)
        let groups: [Group]
        switch asked.sort {
        case .recent:
            groups = byWhen(found, now: now, calendar: calendar)
        case _ where found.count < LibraryShelf.groupsFrom: // E-polka-library-2
            let ordered = asked.sort == .composer ? LibraryShelf.byComposer(found, locale: locale).flatMap(\.pieces) : found
            groups = ordered.isEmpty ? [] : [Group(kind: .all, pieces: ordered)]
        case .composer:
            groups = LibraryShelf.byComposer(found, locale: locale).map { Group(kind: .composer($0.composer), pieces: $0.pieces) }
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

    /// The index at the list's edge, in the list's order: the groups' letters, or by composer the first letters of the
    /// composers' surnames, which the list is sorted by (`LibraryShelf.surname`; folded, in capitals); none for a list
    /// without letter or composer groups, nor for the pieces without a composer.
    var index: [IndexLetter] { // E-polka-library-3
        var letters: [IndexLetter] = []
        for group in groups {
            let letter: String
            switch group.kind {
            case .letter(let initial): letter = initial
            case .composer(let name?):
                letter = LibraryShelf.fold(LibraryShelf.surname(name)).first.map { String($0).uppercased() } ?? ""
            case .composer(nil), .when, .all: continue
            }
            if let last = letters.last, last.letter == letter {
                letters[letters.count - 1] = IndexLetter(letter: letter, group: last.group, pieces: last.pieces + group.pieces.count)
            } else if !letter.isEmpty {
                letters.append(IndexLetter(letter: letter, group: group.id, pieces: group.pieces.count))
            }
        }
        return letters
    }

    /// The index's letter of the first group, in the list's order, among `shown` (the group at the list's top), which the
    /// index marks; nil while none of the groups under a letter is shown.
    func indexLetter(shown: Set<String>) -> IndexLetter? {
        let starts = Dictionary(index.map { ($0.group, $0) }, uniquingKeysWith: { first, _ in first })
        var under: IndexLetter?
        for group in groups {
            if let start = starts[group.id] { under = start }
            if group.kind == .composer(nil) { under = nil }
            if shown.contains(group.id) { return under }
        }
        return nil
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
