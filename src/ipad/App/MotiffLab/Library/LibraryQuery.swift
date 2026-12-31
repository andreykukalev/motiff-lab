import Foundation

/// What a piece holds, to narrow the library by (the list «Материалы»; kit rules, «Библиотека: плотный список»; canvas
/// L2-08): one at a time. Its raw value is kept with a saved selection.
enum LibraryMaterial: String, CaseIterable, Codable, Sendable {
    /// The five signs of a row, in their order: notes wherever they came from, photos of pages as the PDF they are read as.
    case notes, pdf, recording, drafts, marks
    /// «Только PDF без нот».
    case onlyPdf
    /// «iPad прочитает ноты»: a PDF without notes the iPad reads whole or in part, by its check (`PdfMarks`).
    case readable

    static let signs: [LibraryMaterial] = [.notes, .pdf, .recording, .drafts, .marks]

    /// Whether it is of the PDFs without notes, which are checked in the background.
    var isOfPdfsAlone: Bool { self == .onlyPdf || self == .readable }

    /// Whether a piece that holds `sources` has the sign; no piece has one of the PDFs without notes (`PdfMarks.holds`).
    func isIn(_ sources: [LibrarySource]) -> Bool {
        switch self {
        case .notes: sources.contains(.notes)
        case .pdf: sources.contains(.pdf) || sources.contains(.photos)
        case .recording: sources.contains(.recording)
        case .drafts: sources.contains(.drafts)
        case .marks: sources.contains(.marks)
        case .onlyPdf, .readable: false
        }
    }
}

/// What the library is narrowed to: words to find in a title, composer, tag or playlist, and one composer, one tag, one playlist
/// and what the pieces hold; and the order of the list, by the column chosen, either way.
struct LibraryQuery: Equatable, Sendable {
    var search = ""
    var sort = LibrarySort.title
    var ascending = true
    /// Inside a playlist: its own order, until another is chosen there.
    var ownOrder = true
    var composer: String?
    var tag: String?
    var playlist: String?
    /// What the pieces hold («Материалы»).
    var material: LibraryMaterial?
    /// «Для гитары» (v1.9 и-4; UX «Гитара в приложении», «Библиотека»): only the pieces with a guitar draft.
    var forGuitar = false

    /// The order the list has now; choosing one inside a playlist leaves the playlist's own.
    var order: LibrarySort {
        get { playlist != nil && ownOrder ? .own : sort }
        set {
            ownOrder = newValue == .own
            if !ownOrder { sort = newValue }
        }
    }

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
