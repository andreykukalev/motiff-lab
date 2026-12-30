import Foundation

/// What a piece holds, to narrow the library by (the list «Материалы»; kit rules, «Библиотека: плотный список»; canvas
/// L2-08): one at a time. Its raw value is kept with a saved selection.
enum LibraryMaterial: String, CaseIterable, Codable, Sendable {
    /// «Только PDF без нот».
    case onlyPdf
    /// «iPad прочитает ноты»: a PDF without notes the iPad reads whole or in part, by its check (`PdfMarks`).
    case readable
}

/// What the library is narrowed to: words to find in a title, composer, tag or playlist, and one composer, one tag, one playlist
/// and what the pieces hold; and the order of the list, by the column chosen, either way.
struct LibraryQuery: Equatable, Sendable {
    var search = ""
    var sort = LibrarySort.title
    var ascending = true
    var composer: String?
    var tag: String?
    var playlist: String?
    /// What the pieces hold («Материалы»).
    var material: LibraryMaterial?
    /// «Для гитары» (v1.9 и-4; UX «Гитара в приложении», «Библиотека»): only the pieces with a guitar draft.
    var forGuitar = false

    var narrows: Bool {
        !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || composer != nil || tag != nil || playlist != nil || material != nil || forGuitar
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
