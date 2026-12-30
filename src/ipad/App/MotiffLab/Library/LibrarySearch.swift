import Foundation

/// The search for one piece to open by the first letters of its title (instruction of 30 December, part 11, «Поиск везде»), in the
/// list under a piece's title: it finds what the shelf's search does (letter case, «ё» and accents aside: `LibraryShelf.fold`), the titles that begin with what is typed first,
/// then those with words that do, those that hold it, and what has it in its composer, number or tags. Among equals the pieces of the stack go first, then by title.
enum LibrarySearch {
    static func find(_ typed: String, in entries: [LibraryEntry], onStack: (LibraryEntry) -> Bool, locale: Locale) -> [LibraryEntry] {
        let words = LibraryShelf.words(typed)
        guard !words.isEmpty else { return [] }
        let found = entries.filter { LibraryShelf.holds($0, words) }.map { (entry: $0, rank: rank($0, words), away: onStack($0) ? 0 : 1) }
        return found.sorted { one, other in
            (one.rank, one.away) == (other.rank, other.away)
                ? LibraryShelf.before(one.entry, other.entry, locale: locale) : (one.rank, one.away) < (other.rank, other.away)
        }.map(\.entry)
    }

    private static func rank(_ entry: LibraryEntry, _ words: [String]) -> Int {
        let title = LibraryShelf.fold(entry.title)
        if title.hasPrefix(words.joined(separator: " ")) { return 0 }
        let inTitle = title.split { !$0.isLetter && !$0.isNumber }
        if words.allSatisfy({ word in inTitle.contains { $0.hasPrefix(word) } }) { return 1 }
        return words.allSatisfy(title.contains) ? 2 : 3
    }
}
