import Foundation

/// What «Распознать ноты» says of a PDF by its check (canvas PD-15, PD-19, PD-21, PD-22): the pages the iPad reads and those
/// it cannot, named; or why it reads none.
enum PolkaPdfNotesWords {
    /// What it reads, and why not the rest.
    static func offer(_ check: PdfCheck, _ text: UIText) -> String {
        guard check.kind == .part else { return text["polkaPdf.notes.offer"] }
        // Photographed or scanned pages, then those a notation program drew in a way the reader does not know.
        let photos = check.unread.filter { $0.reason == "image" }.map(\.page)
        let others = check.unread.filter { $0.reason != "image" }.map(\.page)
        return [
            said(check.read, one: "polkaPdf.notes.part.page", more: "polkaPdf.notes.part.pages", text),
            said(photos, one: "polkaPdf.notes.part.photo.page", more: "polkaPdf.notes.part.photo.pages", text),
            said(others, one: "polkaPdf.notes.part.unknown.page", more: "polkaPdf.notes.part.unknown.pages", text),
        ].compactMap { $0 }.joined(separator: " ")
    }

    /// What of the PDF stays without notes; nil when each page is read.
    static func left(_ check: PdfCheck, _ text: UIText) -> String? {
        said(check.unread.map(\.page), one: "polkaPdf.notes.part.left.page", more: "polkaPdf.notes.part.left.pages", text)
    }

    /// «Прочитать ноты», «Прочитать 3 страницы».
    static func button(_ check: PdfCheck, _ text: UIText) -> String {
        check.kind == .part ? text.count("polkaPdf.notes.part.read", check.read.count) : text["polkaPdf.notes.read"]
    }

    /// Why it reads none.
    static func refusal(_ check: PdfCheck, _ text: UIText) -> String {
        switch check.kind {
        case .scan: text["polkaPdf.notes.scan"]
        case .text: text["polkaPdf.notes.text"]
        case .unreadable, .whole, .part: text["polkaPdf.notes.unknown"]
        }
    }

    /// The words of `one` page or of `more`; nil of none.
    private static func said(_ pages: [Int], one: String, more: String, _ text: UIText) -> String? {
        pages.isEmpty ? nil : text.format(pages.count == 1 ? one : more, named(pages, text))
    }

    /// «2», «4 и 5», «1–3 и 6»: three or more in a row by the first and the last.
    static func named(_ pages: [Int], _ text: UIText) -> String {
        var runs: [ClosedRange<Int>] = []
        for page in pages.sorted() {
            if let last = runs.last, last.upperBound + 1 == page { runs[runs.count - 1] = last.lowerBound...page } else { runs.append(page...page) }
        }
        return text.listed(runs.flatMap { $0.count > 2 ? ["\($0.lowerBound)–\($0.upperBound)"] : $0.map(String.init) })
    }
}
