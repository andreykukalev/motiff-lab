import Foundation

/// How the list of pieces is ordered: by title (the default), by composer, the one opened last first, or inside a playlist
/// in the player's own order (the default there, v1.7 p-4; elsewhere it is by title).
enum LibrarySort: String, CaseIterable, Sendable {
    case recent, title, composer, own
}

/// The library's tabs (spec library-on-call §3, Andrei 2026-12-01): every piece as a list, and the playlists with their
/// pieces. The composers are an order of the list («По композитору»), the pieces opened last are its order by «Открыто» and
/// the work to come back to is «Продолжить» (`RecentPieces`); the pieces saved online that are not here are a section at
/// the list's end while there are some.
enum LibraryTab: String, CaseIterable, Sendable {
    case all, playlists
}

/// A line of the Playlists tab: a playlist and how many pieces it holds, its id and its pieces (project ids) in the player's
/// order (v1.7 p-4).
struct LibraryGroup: Identifiable, Equatable, Sendable {
    let name: String?
    let count: Int
    var playlist: String?
    var order: [String] = []

    /// A playlist's line: its pieces on this iPad counted, those saved only online not.
    static func of(_ playlist: ShelfPlaylist, _ entries: [LibraryEntry]) -> LibraryGroup {
        let here = Set(entries.compactMap(\.project))
        return LibraryGroup(name: playlist.name, count: playlist.pieces.filter(here.contains).count, playlist: playlist.id, order: playlist.pieces)
    }

    var id: String { name ?? "" }

    /// The first letter of the name, folded and in capitals, for the index at the list's edge.
    var initial: String {
        name.flatMap { LibraryShelf.fold($0).first }.map { String($0).uppercased() } ?? ""
    }
}

/// A line of the index at the list's edge (`LibraryShelf.indexMarks`): a letter drawn, or a dot for the letters left out
/// after it, which leads to the first of them.
struct LibraryIndexMark: Equatable, Sendable {
    let letter: String
    let drawn: Bool
}

/// The pieces of one composer in the panel's «По композитору», under the composer's name; no name for the pieces without one.
struct LibrarySection: Identifiable, Equatable, Sendable {
    let composer: String?
    let pieces: [LibraryEntry]

    var id: String { composer ?? "" }
}

/// What the library is narrowed to: words to find in a title, composer, tag or playlist, and one composer, one tag and one
/// playlist; and the order of the list, by the column chosen, either way.
struct LibraryQuery: Equatable, Sendable {
    var search = ""
    var sort = LibrarySort.title
    var ascending = true
    var composer: String?
    var tag: String?
    var playlist: String?
    /// «Без нот» (version 0.5): only the pieces that are only a PDF.
    var withoutNotes = false
    /// «Для гитары» (v1.9 и-4; UX «Гитара в приложении», «Библиотека»): only the pieces with a guitar draft.
    var forGuitar = false

    var narrows: Bool {
        !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || composer != nil || tag != nil || playlist != nil || withoutNotes || forGuitar
    }

    /// Search and filters cleared; the order stays.
    var cleared: LibraryQuery {
        LibraryQuery(sort: sort, ascending: ascending)
    }

    /// Ordered by this column: the same column again turns the order round, another one starts its natural way (titles
    /// and composers from A, the last opened first).
    func sorted(by column: LibrarySort) -> LibraryQuery {
        var next = self
        next.ascending = column == sort ? !ascending : true
        next.sort = column
        return next
    }
}

/// One piece on the shelf: its project file and the title, composer, tags and playlists its line shows.
struct LibraryEntry: Identifiable, Equatable, Sendable {
    let url: URL
    /// Its project's id, by which the playlists hold it (nil while its file cannot be read).
    let project: String?
    let title: String
    let composer: String?
    let tags: [String]
    /// The playlists it is on, by name, in the order of the library's playlists file (v1.7 p-4).
    let playlists: [String]
    /// When the piece was last opened: as its file says (`PieceSummary.opened`, written at each save on any device), else
    /// when the file was last changed, or later as this iPad knows (`RecentPieces.opened`): the line's date and the order by date.
    let modified: Date
    /// The title, composer, tags and playlists in one folded text, for search.
    let folded: String
    /// Its first PDF, photos or recording that is not on this iPad, said on its line (version 0.3); nil when all are here.
    var originalAway: OriginalAway?
    /// A piece that is only a PDF, whose notes can be recognised (version 0.5, «Распознать ноты» for several), and its pages.
    var withoutNotes = false
    var pages = 0
    /// A piece that is only its recording: the recording's original as music-core opens it (its first), for «Ваше место»
    /// (`ViewStates.recordingPlace`); nil for any other piece.
    var recording: String?
    /// The sources it really has, for the small icons on its line (v0.5.6, #533 section 10).
    var sources: [LibrarySource] = []

    var id: URL { url }

    init(url: URL, project: String? = nil, title: String, composer: String?, tags: [String], playlists: [String] = [], modified: Date) {
        self.url = url
        self.project = project
        self.title = title
        self.composer = composer
        self.tags = tags
        self.playlists = playlists
        self.modified = modified
        folded = LibraryShelf.fold(([title, composer ?? ""] + tags + playlists).joined(separator: "\n"))
    }

    /// The first letter of the title, folded and in capitals, for the index at the list's edge ("É" files under "E").
    var initial: String {
        LibraryShelf.fold(title).first.map { String($0).uppercased() } ?? ""
    }
}

/// What one tab of the library shows: its pieces, searched, filtered and ordered as asked, or on the Playlists tab their
/// lines until one is picked; and whether the index at the list's edge leads into it (a list ordered from A).
struct LibraryPage: Equatable, Sendable {
    let pieces: [LibraryEntry]
    /// The playlists' lines, on their tab before one is picked; nil otherwise.
    let groups: [LibraryGroup]?
    let indexed: Bool

    static func of(
        _ entries: [LibraryEntry], _ query: LibraryQuery, tab: LibraryTab, picked: LibraryGroup?, playlists: [ShelfPlaylist] = [], locale: Locale
    ) -> LibraryPage {
        let fromA = query.sort == .title && query.ascending
        switch tab {
        case .all:
            return LibraryPage(pieces: LibraryShelf.apply(entries, query, locale: locale), groups: nil, indexed: fromA)
        case .playlists:
            // The playlist is picked here, not by a filter; search still narrows.
            let searched = LibraryShelf.apply(entries, LibraryQuery(search: query.search, sort: query.sort, ascending: query.ascending, withoutNotes: query.withoutNotes, forGuitar: query.forGuitar), locale: locale)
            if let picked {
                return LibraryPage(pieces: LibraryShelf.pieces(on: picked, searched, own: query.sort == .own), groups: nil, indexed: fromA)
            }
            return LibraryPage(pieces: [], groups: LibraryShelf.playlistRows(playlists, searched, searching: query.narrows, locale: locale), indexed: true)
        }
    }

    var isEmpty: Bool { groups?.isEmpty ?? pieces.isEmpty }

    /// Each line's initial, in the order shown, for the index.
    var initials: [String] { groups?.map(\.initial) ?? pieces.map(\.initial) }

    /// The id of the line at a place in the list, to bring it into view.
    func id(at index: Int) -> AnyHashable {
        if let groups { return AnyHashable(groups[index].id) }
        return AnyHashable(pieces[index].id)
    }
}

/// The library's search, filters and order (version 0.2), the web app's rules (archive/web/src/MotiffLab.Web/Projects/LibraryShelf.cs):
/// pure functions over the cards, so the shelf narrows as the player types without reading a project file again. Search
/// ignores letter case and accents ("fur elise" finds "Für Elise", "ежи" finds "Ёжик", and "и" finds "й").
enum LibraryShelf {
    /// The latin capitals of the index at the list's edge; Cyrillic ones follow when a title starts with one.
    static let latin = (UInt8(ascii: "A")...UInt8(ascii: "Z")).map { String(UnicodeScalar($0)) }
    static let cyrillic = "АБВГДЕЖЗИКЛМНОПРСТУФХЦЧШЩЭЮЯ".map(String.init)

    /// The projects saved online that are not here, narrowed by the search as the pieces are, from A.
    static func online(_ projects: [OnlineProject], search: String, locale: Locale) -> [OnlineProject] {
        let words = fold(search).split(whereSeparator: \.isWhitespace).map(String.init)
        return projects
            .filter { project in words.allSatisfy { fold(project.title).contains($0) } }
            .sorted { compare($0.title, $1.title, locale: locale) == .orderedAscending }
    }

    /// The title a piece's properties keep: what the player typed, or nil (the file's own) when it is empty or just what
    /// the file says, so a title the field starts with is never fixed as the player's (#479).
    static func playersTitle(_ typed: String, file: String) -> String? {
        guard let typed = clean(typed) else { return nil }
        return typed == clean(file) ? nil : typed
    }

    /// The pieces given under their composers (the panel's «По композитору», spec library-on-call §2): each composer once
    /// whatever its letter case, by surname (`surname`), with their pieces from A; the pieces without a composer last.
    static func byComposer(_ entries: [LibraryEntry], locale: Locale) -> [LibrarySection] {
        let fromA = entries.sorted { before($0, $1, locale: locale) }
        let named = composers(entries, locale: locale).map { name in
            LibrarySection(composer: name, pieces: fromA.filter { same($0.composer, name) })
        }
        let without = fromA.filter { $0.composer == nil }
        return named + (without.isEmpty ? [] : [LibrarySection(composer: nil, pieces: without)])
    }

    /// The library's playlists (v1.7 p-4), in the language's order, each with how many of its pieces are here, an empty one
    /// too; while a search narrows the shelf, only those with a piece it finds.
    static func playlistRows(_ playlists: [ShelfPlaylist], _ entries: [LibraryEntry], searching: Bool, locale: Locale) -> [LibraryGroup] {
        playlists
            .map { LibraryGroup.of($0, entries) }
            .filter { !searching || $0.count > 0 }
            .sorted { compare($0.name ?? "", $1.name ?? "", locale: locale) == .orderedAscending }
    }

    /// The pieces on a playlist that are here: in the player's order (`own`, new ones at the end), else in the order given.
    static func pieces(on playlist: LibraryGroup, _ entries: [LibraryEntry], own: Bool) -> [LibraryEntry] {
        let place = Dictionary(playlist.order.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        let on = entries.filter { $0.project.map { place[$0] != nil } ?? false }
        guard own else { return on }
        // Two files of one project (a copy made in Files) stand together, in the order given.
        return on.enumerated().sorted { (place[$0.element.project ?? ""] ?? 0, $0.offset) < (place[$1.element.project ?? ""] ?? 0, $1.offset) }.map(\.element)
    }

    static func apply(_ entries: [LibraryEntry], _ query: LibraryQuery, locale: Locale) -> [LibraryEntry] {
        let ordered = order(filter(entries, query), query.sort, locale: locale)
        return query.ascending ? ordered : ordered.reversed()
    }

    private static func filter(_ entries: [LibraryEntry], _ query: LibraryQuery) -> [LibraryEntry] {
        let words = fold(query.search).split(whereSeparator: \.isWhitespace).map(String.init)
        return entries.filter { entry in
            words.allSatisfy { entry.folded.contains($0) }
                && (query.composer.map { same(entry.composer, $0) } ?? true)
                && (query.tag.map { tag in entry.tags.contains { same($0, tag) } } ?? true)
                && (query.playlist.map { playlist in entry.playlists.contains { same($0, playlist) } } ?? true)
                && (!query.withoutNotes || entry.withoutNotes)
                && (!query.forGuitar || entry.sources.contains(.guitar))
        }
    }

    private static func order(_ found: [LibraryEntry], _ sort: LibrarySort, locale: Locale) -> [LibraryEntry] {
        switch sort {
        case .recent:
            return found.sorted { $0.modified > $1.modified }
        case .title, .own:
            return found.sorted { before($0, $1, locale: locale) }
        case .composer:
            return found.sorted { first, second in
                switch (first.composer, second.composer) {
                case let (one?, other?) where compareComposers(one, other, locale: locale) != .orderedSame:
                    return compareComposers(one, other, locale: locale) == .orderedAscending
                case (nil, _?):
                    return false
                case (_?, nil):
                    return true
                default:
                    return before(first, second, locale: locale)
                }
            }
        }
    }

    /// The composers on the shelf, each once whatever its letter case, by surname (`surname`).
    static func composers(_ entries: [LibraryEntry], locale: Locale) -> [String] {
        distinct(entries.compactMap(\.composer), locale: locale, order: compareComposers)
    }

    /// The word a composer's name is filed under (answer 9 of build 1.20, canvas B-60): the part before a comma in
    /// «Бах, Иоганн Себастьян», else the last word, so a particle is never it («Людвиг ван Бетховен» is «Бетховен»);
    /// a name of one word is itself.
    static func surname(_ composer: String) -> String {
        let beforeComma = composer.firstIndex(of: ",").flatMap { clean(String(composer[..<$0])) }
        return beforeComma ?? composer.split(whereSeparator: \.isWhitespace).last.map(String.init) ?? composer
    }

    /// The order of two composers wherever they are listed: by surname in the language's order, two of one surname by
    /// the whole name.
    private static func compareComposers(_ one: String, _ other: String, locale: Locale) -> ComparisonResult {
        let bySurname = compare(surname(one), surname(other), locale: locale)
        return bySurname == .orderedSame ? compare(one, other, locale: locale) : bySurname
    }

    /// The tags on the shelf, each once whatever its letter case, in the language's order.
    static func tags(_ entries: [LibraryEntry], locale: Locale) -> [String] {
        distinct(entries.flatMap(\.tags), locale: locale)
    }

    /// How many tags the library's column lists before «Все теги» (kit rules, 22.12: «три тега»; four before).
    static let columnTagCount = 3

    /// From how many pieces found the library's list stands in groups by letter or composer (kit rules «Полка»,
    /// «Библиотека: карточка пьесы», L2-01, L2-03); fewer stand in one list.
    static let groupsFrom = 20

    /// The shelf's tags from the one on most pieces down, those on as many pieces in the language's order; a tag is one
    /// whatever its letter case, as `tags` keeps it. The pieces are counted in one pass over the shelf.
    static func tagsByUse(_ entries: [LibraryEntry], locale: Locale) -> [String] {
        var pieces: [String: Int] = [:]
        for entry in entries {
            for tag in Set(entry.tags.map { $0.lowercased() }) { pieces[tag, default: 0] += 1 }
        }
        var uses: [(tag: String, place: Int, pieces: Int)] = []
        for (place, tag) in tags(entries, locale: locale).enumerated() {
            uses.append((tag: tag, place: place, pieces: pieces[tag.lowercased()] ?? 0))
        }
        uses.sort { one, other in
            one.pieces == other.pieces ? one.place < other.place : one.pieces > other.pieces
        }
        return uses.map(\.tag)
    }

    /// The tags the library's column lists (brief 6.8.2 and 7.22, item 5): the three most used of `byUse`, the rest
    /// behind «Все теги». The tag the pieces are narrowed to (`chosen`) stays listed after them while it is none of
    /// the three, so the section shown is always marked in the column.
    static func columnTags(_ byUse: [String], chosen: String?) -> [String] {
        let listed = Array(byUse.prefix(columnTagCount))
        guard let chosen = chosen.flatMap({ picked in byUse.first { same($0, picked) } }), !listed.contains(chosen) else { return listed }
        return listed + [chosen]
    }

    /// The playlists on the shelf, each once whatever its letter case, in the language's order.
    static func playlists(_ entries: [LibraryEntry], locale: Locale) -> [String] {
        distinct(entries.flatMap(\.playlists), locale: locale)
    }

    /// The query with a composer, tag or playlist that no piece has any more taken off, written as the shelf now writes it.
    static func kept(_ query: LibraryQuery, composers: [String], tags: [String], playlists: [String] = []) -> LibraryQuery {
        var kept = query
        kept.composer = query.composer.flatMap { picked in composers.first { same($0, picked) } }
        kept.tag = query.tag.flatMap { picked in tags.first { same($0, picked) } }
        kept.playlist = query.playlist.flatMap { picked in playlists.first { same($0, picked) } }
        return kept
    }

    /// The alphabets of the index at the list's edge: the interface language's own first (Russian: the Cyrillic
    /// capitals), the other after it only when a line starts with one of its letters.
    static func indexAlphabets(_ initials: [String], language: String) -> [[String]] {
        let own = language == "ru" ? cyrillic : latin
        let other = language == "ru" ? latin : cyrillic
        return [own] + (initials.contains { other.contains($0) } ? [other] : [])
    }

    /// The index in the `lines` its room holds (canvas B-58): every letter while they fit; else the alphabets thinned
    /// until they do, the last one first, each to every third letter, then every fourth and so on, with the alphabet's
    /// last letter kept and a dot between two letters for the ones left out between them. Never longer than `lines`
    /// while an alphabet can still be thinned.
    static func indexMarks(_ alphabets: [[String]], lines: Int) -> [LibraryIndexMark] {
        var steps = alphabets.map { _ in 1 }
        var marks = alphabets.flatMap { thinned($0, every: 1) }
        var turn = alphabets.count - 1
        while marks.count > lines, zip(alphabets, steps).contains(where: { $0.count > $1 }) {
            if alphabets[turn].count > steps[turn] { steps[turn] = max(steps[turn] + 1, 3) }
            marks = zip(alphabets, steps).flatMap { thinned($0, every: $1) }
            turn = turn == 0 ? alphabets.count - 1 : turn - 1
        }
        return marks
    }

    /// Every `step`-th letter of an alphabet and its last, with a dot for the letters left out between two.
    private static func thinned(_ alphabet: [String], every step: Int) -> [LibraryIndexMark] {
        guard step > 1, let last = alphabet.indices.last else { return alphabet.map { LibraryIndexMark(letter: $0, drawn: true) } }
        var kept = Array(stride(from: 0, to: last, by: step))
        kept.append(last)
        var marks: [LibraryIndexMark] = []
        for (place, index) in kept.enumerated() {
            marks.append(LibraryIndexMark(letter: alphabet[index], drawn: true))
            if place + 1 < kept.count, kept[place + 1] > index + 1 {
                marks.append(LibraryIndexMark(letter: alphabet[index + 1], drawn: false))
            }
        }
        return marks
    }

    /// Where a letter of the index leads in a list ordered from A, given each line's initial: the first line filed under
    /// it, else the first after it, else the last line; nil for an empty list.
    static func target(_ letter: String, in initials: [String], locale: Locale) -> Int? {
        let found = initials.firstIndex { initial in
            initial == letter || compare(initial, letter, locale: locale) == .orderedDescending
        }
        return found ?? (initials.isEmpty ? nil : initials.count - 1)
    }

    /// The composers in the library that hold what is typed, to pick instead of typing on; none once one is typed whole.
    static func composerSuggestions(_ typed: String, _ composers: [String]) -> [String] {
        guard let wanted = clean(typed).map(fold), !composers.contains(where: { fold($0) == wanted }) else { return [] }
        return Array(composers.filter { fold($0).contains(wanted) }.prefix(5))
    }

    /// Lower case without accents: "Für Élise" is "fur elise", "Ёлка" is "елка", "й" is "и".
    static func fold(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in text.decomposedStringWithCanonicalMapping.unicodeScalars
        where scalar.properties.generalCategory != .nonspacingMark {
            scalars.append(scalar)
        }
        return String(scalars).lowercased()
    }

    /// One line of text, as music-core keeps it (PieceMetadata.Clean): runs of white space as one space, trimmed; nil when
    /// nothing is left.
    static func clean(_ value: String?) -> String? {
        guard let value else { return nil }
        let cleaned = value.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return cleaned.isEmpty ? nil : cleaned
    }

    /// The piece's tags (or playlists) with one more at the end, cleaned; a name already there in any letter case is not
    /// added again, and one the library has in another letter case is taken as the library writes it.
    static func adding(_ typed: String, to tags: [String], library: [String] = []) -> [String] {
        guard let clean = clean(typed) else { return tags }
        let tag = library.first { same($0, clean) } ?? clean
        return tags.contains { same($0, tag) } ? tags : tags + [tag]
    }

    /// The library's tags not on the piece yet, narrowed to those holding what is typed.
    static func suggestions(_ library: [String], excluding tags: [String], typed: String) -> [String] {
        let wanted = clean(typed).map(fold)
        return library.filter { tag in
            !tags.contains { same($0, tag) } && (wanted.map { fold(tag).contains($0) } ?? true)
        }
    }

    private static func same(_ one: String?, _ other: String) -> Bool {
        one?.caseInsensitiveCompare(other) == .orderedSame
    }

    private static func compare(_ one: String, _ other: String, locale: Locale) -> ComparisonResult {
        one.compare(other, options: [.caseInsensitive, .diacriticInsensitive], range: nil, locale: locale)
    }

    private static func before(_ one: LibraryEntry, _ other: LibraryEntry, locale: Locale) -> Bool {
        let order = compare(one.title, other.title, locale: locale)
        return order == .orderedSame ? one.url.path < other.url.path : order == .orderedAscending
    }

    private static func distinct(
        _ texts: [String], locale: Locale, order: (String, String, Locale) -> ComparisonResult = compare
    ) -> [String] {
        var seen = Set<String>()
        let unique = texts.filter { seen.insert($0.lowercased()).inserted }
        return unique.sorted { order($0, $1, locale) == .orderedAscending }
    }
}

/// What a piece really holds, in the order the library shows them as small quiet icons (v0.5.6, #533 section 10): PDF,
/// notes, then since v1.13 (library-cards) whether the notes were recognised from pages or a recording, then the recording
/// and the other sources, the player's marks and drafts. A new kind is one more case here, one more line in `of` and one
/// more icon in `SourceIcons`. Since v1.9 и-4 a guitar draft is the last (UX «Гитара в приложении»: «маленький значок
/// гитары»), read from the summary.
enum LibrarySource: CaseIterable, Equatable, Sendable {
    case pdf, notes, scanned, heard, recording, photos, midi, marks, drafts, guitar

    /// The piece's sources from its summary (no change to the project file): only what is there, each once, in order. A
    /// recording heard into notes keeps no sound, so it shows its notes only; notes read from a PDF piece the library hides
    /// behind them show that PDF too.
    static func of(_ summary: PieceSummary?) -> [LibrarySource] {
        guard let summary else { return [] }
        var has: Set<LibrarySource> = []
        if summary.readFrom != nil { has.insert(.pdf) }
        if summary.hasNotes { has.insert(.notes) }
        for original in summary.originals {
            switch original.kind {
            case "pdf": has.insert(.pdf)
            case "images": has.insert(.photos)
            case "audio": has.insert(.recording)
            // The file the notes were imported from is the notes; another MIDI file is a version of its own.
            case "midi" where original.id != OriginalEntry.sourceFileId: has.insert(.midi)
            default: break
            }
        }
        switch summary.origin {
        case "scanned": has.insert(.scanned)
        case "transcribed": has.insert(.heard)
        default: break
        }
        if summary.marks > 0 { has.insert(.marks) }
        if summary.drafts > 0 { has.insert(.drafts) }
        if summary.guitar { has.insert(.guitar) }
        return allCases.filter(has.contains)
    }
}

extension LibraryEntry {
    /// The line of a project file: the title the player set or the one the score names, else the file's name; the composer
    /// the player set or the score names; the player's tags; the playlists it is on (the library's playlists file, by its
    /// project id); when it was opened last; what it holds.
    static func of(_ entry: ProjectFiles.Entry, _ summary: PieceSummary?, playlists: [String] = [], openedHere: Date? = nil) -> LibraryEntry {
        var line = LibraryEntry(
            url: entry.url,
            project: summary?.id,
            title: summary?.shownTitle(else: entry.title) ?? entry.title,
            composer: summary?.composer,
            tags: summary?.tags ?? [],
            playlists: playlists,
            modified: max(summary?.opened ?? entry.modified, openedHere ?? .distantPast)
        )
        line.originalAway = OriginalAway.of(summary)
        line.sources = LibrarySource.of(summary)
        if let summary, !summary.hasNotes, summary.document || AwayPdf.isAway(summary) {
            line.withoutNotes = true
            line.pages = max(1, summary.originals.first(where: \.isDocument)?.pages ?? summary.documentPages.count)
        } else if let summary, summary.isRecordingOnly {
            line.recording = summary.originals.first { $0.kind == "audio" }?.id
        }
        return line
    }
}
