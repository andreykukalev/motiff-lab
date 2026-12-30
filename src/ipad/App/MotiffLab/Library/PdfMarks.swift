import Foundation

/// The PDF of a piece that is only a PDF, as its project file describes it.
struct LibraryPdf: Equatable, Sendable {
    /// What its check is kept by: its fingerprint, so the same file under another name is checked once; in a piece of an old
    /// build, whose file has none, the piece's own id: it gets a fingerprint with the first change of its PDF.
    let content: String?
    /// It is not on this iPad, as far as the links say.
    let isAway: Bool
}

extension PieceSummary {
    /// How many pages the PDF of a piece that is only a PDF has.
    var pdfPages: Int { max(1, originals.first(where: \.isDocument)?.pages ?? documentPages.count) }
}

/// What the library knows of a PDF without notes.
enum PdfMark: Equatable, Sendable {
    case checked(PdfCheck)
    /// It is not on this iPad: there is nothing to check, and nothing to read.
    case away
}

/// A check as it is kept, with the reader that made it: one that has learned something since checks again what was not read.
struct KeptPdfCheck: Codable, Equatable, Sendable {
    let engine: String
    let check: PdfCheck
}

/// The checks of the library's PDFs, by content, and the PDFs found not to be where their links lead. Written by
/// `PdfChecks` alone, but for `staying`.
struct PdfMarks: Equatable, Sendable {
    var kept: [String: KeptPdfCheck] = [:]
    /// The pieces whose PDF was looked for since the app started and is not there.
    var away: Set<URL> = []
    /// The PDFs music-core gave no answer to since the app started, by content: nothing is said of them.
    var unanswered: Set<String> = []
    /// The pieces that keep their place in the list «iPad прочитает ноты» whatever became of them (`PolkaLibraryBrowser`,
    /// in the marks it makes its list by).
    var staying: Set<URL> = []

    /// Nil for a piece with notes, and for a PDF not checked yet.
    func of(_ entry: LibraryEntry) -> PdfMark? {
        guard let pdf = entry.pdf else { return nil }
        if pdf.isAway || away.contains(entry.url) { return .away }
        return pdf.content.flatMap { kept[$0] }.map { .checked($0.check) }
    }

    /// Whether a piece without notes waits for its check no more.
    func isChecked(_ entry: LibraryEntry) -> Bool {
        of(entry) != nil || entry.pdf?.content.map(unanswered.contains) != false
    }

    /// Whether `entry` is one the list «Материалы» narrows to.
    func holds(_ material: LibraryMaterial, _ entry: LibraryEntry) -> Bool {
        switch material {
        case .onlyPdf: return entry.pdf != nil
        case .readable:
            if staying.contains(entry.url) { return true }
            guard case .checked(let check) = of(entry) else { return false }
            return check.isReadable
        }
    }
}
