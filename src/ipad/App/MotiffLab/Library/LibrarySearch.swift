import Foundation

/// The search for one piece to open by the first letters of its title (instruction of 30 December, part 11, «Поиск везде»): it finds
/// what the shelf's search does (letter case, «ё» and accents aside: `LibraryShelf.fold`), the titles that begin with what is typed first,
/// then those with words that do, those that hold it, and what has it in its composer, number or tags.
enum LibrarySearch {
    /// For the list under a piece's title: among equals the pieces of the stack go first, then by title.
    static func find(_ typed: String, in entries: [LibraryEntry], onStack: (LibraryEntry) -> Bool, locale: Locale) -> [LibraryEntry] {
        let words = LibraryShelf.words(typed)
        guard !words.isEmpty else { return [] }
        let found = entries.filter { LibraryShelf.holds($0, words) }.sorted { LibraryShelf.before($0, $1, locale: locale) }
        return ranked(found.filter(onStack) + found.filter { !onStack($0) }, words)
    }

    /// The pieces found by `words` (`LibraryShelf.words`) in the search's order, equals in the order given; with no words as given.
    static func ranked(_ found: [LibraryEntry], _ words: [String]) -> [LibraryEntry] {
        guard !words.isEmpty else { return found }
        let ranks = Dictionary(grouping: found) { rank($0, words) }
        return ranks.keys.sorted().flatMap { ranks[$0] ?? [] }
    }

    private static func rank(_ entry: LibraryEntry, _ words: [String]) -> Int {
        let title = LibraryShelf.fold(entry.title)
        if title.hasPrefix(words.joined(separator: " ")) { return 0 }
        let inTitle = title.split { !$0.isLetter && !$0.isNumber }
        if words.allSatisfy({ word in inTitle.contains { $0.hasPrefix(word) } }) { return 1 }
        return words.allSatisfy(title.contains) ? 2 : 3
    }
}
