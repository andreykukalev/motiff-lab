import PDFKit

/// The end of a PDF while its pages turn, for the stack read at sight in a row (PolkaSightInTurn).
@MainActor
struct PdfEnd {
    let pages: BarPdfView

    /// Whether a turn forward has nowhere to go: the last view, at its end where it is taller than the room.
    var isReached: Bool {
        guard let paging = pages.paging, let document = pages.document, let scroll = pages.scroll, pages.ahead == nil, !pages.zoomed,
              let page = document.page(at: pages.first - 1),
              PdfTurn.viewPages(pages.first, count: document.pageCount, size: paging).last == document.pageCount else { return false }
        let rest = pages.restOffset(page, at: 0, in: scroll)
        let end = pages.restOffset(page, at: 1, in: scroll) - rest
        return PdfTurn.within(top: scroll.contentOffset.y - rest, room: scroll.bounds.height, end: end, by: 1).turn != 0
    }
}
