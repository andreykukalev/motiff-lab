import Foundation

/// A change of the library's tags over several pieces at once (brief 6.8.2 items 4 and 8): tags put on the pieces chosen
/// («Поставить тег»), a tag renamed everywhere (to another tag's name, the two merged: «слить»), a tag taken off every
/// piece. Each piece's tags are written into its project file through the kept path (`PieceDetailsFile.save`, its
/// title and composer kept as they are), only the pieces whose tags change, and the library is read again.
enum PolkaLibraryTagEdit: Equatable, Sendable {
    case add([String])
    case rename(String, to: String)
    case remove(String)

    /// A piece's tags after the change, in their order, each once whatever its letter case; `library` are the library's
    /// tags, whose letter case a tag typed in another one takes.
    func applied(to tags: [String], library: [String]) -> [String] {
        switch self {
        case .add(let added):
            return added.reduce(tags) { LibraryShelf.adding($1, to: $0, library: library) }
        case .rename(let old, let new):
            guard let clean = LibraryShelf.clean(new), tags.contains(where: { Self.same($0, old) }) else { return tags }
            let named = library.first { Self.same($0, clean) && !Self.same($0, old) } ?? clean
            return tags.map { Self.same($0, old) ? named : $0 }.reduce(into: [String]()) { kept, tag in
                if !kept.contains(where: { Self.same($0, tag) }) { kept.append(tag) }
            }
        case .remove(let tag):
            return tags.filter { !Self.same($0, tag) }
        }
    }

    /// The change written into the pieces at `urls`; whether every piece took it. The library is read again either way.
    @MainActor
    func write(to urls: [URL], in library: LibraryModel) async -> Bool {
        var done = true
        for url in urls {
            guard let summary = library.summaries[url] else { continue }
            let tags = applied(to: summary.tags, library: library.tags)
            guard tags != summary.tags else { continue }
            do {
                // The piece that sounds under the library is open: written past it, it would write its old tags back.
                let open = library.piece?.file == url ? library.piece?.id : nil
                try await PieceDetailsFile.save(url, open: open, title: summary.playersTitle, composer: summary.playersComposer, tags: tags)
            } catch {
                done = false
            }
        }
        await library.reload()
        return done
    }

    /// The pieces a rename or a removal reaches: those with the tag.
    static func pieces(with tag: String, in entries: [LibraryEntry]) -> [URL] {
        entries.filter { $0.tags.contains { same($0, tag) } }.map(\.url)
    }

    private static func same(_ one: String, _ other: String) -> Bool {
        one.caseInsensitiveCompare(other) == .orderedSame
    }
}
