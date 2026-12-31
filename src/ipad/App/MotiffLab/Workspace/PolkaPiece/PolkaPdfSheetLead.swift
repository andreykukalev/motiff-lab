import Combine
import PDFKit

/// What of a PDF its pages show now, in pages (`SheetInView`), and the pages led by the map's frame and by the strip at the sheet's right
/// edge: the PDF's side of what the notes' page does itself (Scripts/score/sheet-stretch.ts), by the same rule: pages side by side are
/// one line, read across, and the gap under a page is of it. A turn shows the next view whole, so the pages are turned once at a time,
/// and then to where the finger is by then.
@MainActor
final class PolkaPdfSheetLead {
    /// Pages side by side, or one: the pages `first` on, and where they lie down the sheet.
    struct Row: Equatable {
        let first: Int
        let pages: Int
        let top: CGFloat
        let bottom: CGFloat
    }

    /// The rows are measured once for a layout of the pages.
    private struct Layout: Equatable {
        let size: CGSize
        let first: Int
        let mode: PDFDisplayMode
    }

    let inView = SheetInView()
    let scrolling = PolkaScrollWatch()
    private let pdf: PdfController
    private var measured: (layout: Layout, rows: [Row])?
    private weak var followed: UIScrollView?
    private var following: AnyCancellable?
    private var wanted: Range<Double>?
    /// The pages turned to by `lead` and not at rest yet.
    private var turning = false

    init(pdf: PdfController) {
        self.pdf = pdf
        scrolling.byHand = { [weak pdf] in (pdf?.view as? BarPdfView)?.pair.turnedByHand() }
    }

    /// The pages are at rest where they were brought: what they show is read, their scroll followed from now on, and a turn the finger
    /// has asked for meanwhile made.
    func rested() {
        turning = false
        // What was read in the middle of a turn may be of pages not yet laid out.
        measured = nil
        if let scroll = pdf.view?.scroll, scroll !== followed {
            followed = scroll
            scrolling.watch(scroll)
            following = scroll.publisher(for: \.contentOffset).removeDuplicates().sink { [weak self] _ in self?.read() }
        }
        read()
        if let next = wanted { lead(to: next) }
    }

    /// The sheet at a stretch of the PDF, in pages; «По страницам» the view with its middle. Scrolls or turns the pages; not under the pencil.
    func lead(to stretch: Range<Double>) {
        wanted = nil
        guard let view = pdf.view as? BarPdfView, let scroll = view.scroll, let document = view.document, !pdf.ink.down else { return }
        if let paging = view.paging {
            let first = Self.first(for: stretch, count: document.pageCount, size: paging)
            if first != view.first {
                if turning { return wanted = stretch }
                turning = true
                return pdf.turn(to: first, led: true)
            }
        }
        guard let top = Self.top(of: stretch.lowerBound, in: rows(view, scroll)) else { return }
        view.pair.turnedByHand()
        let least = -scroll.adjustedContentInset.top
        let most = max(scroll.contentSize.height + scroll.adjustedContentInset.bottom - scroll.bounds.height, least)
        scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: min(max(top, least), most)), animated: false)
    }

    private func read() {
        guard let view = pdf.view as? BarPdfView, let scroll = view.scroll, scroll.bounds.height > 0,
              let stretch = Self.stretch(from: scroll.contentOffset.y, to: scroll.contentOffset.y + scroll.bounds.height, in: rows(view, scroll)) else { return }
        inView.shows(SheetInView.Shown(stretch: stretch, lines: stretch))
    }

    private func rows(_ view: BarPdfView, _ scroll: UIScrollView) -> [Row] {
        let layout = Layout(size: scroll.contentSize, first: view.paging == nil ? 0 : view.first, mode: view.displayMode)
        if let measured, measured.layout == layout { return measured.rows }
        let rows = measure(view, scroll)
        measured = (layout, rows)
        return rows
    }

    private func measure(_ view: BarPdfView, _ scroll: UIScrollView) -> [Row] {
        guard let document = view.document else { return [] }
        let groups: [ClosedRange<Int>]
        if let paging = view.paging {
            let shown = PdfTurn.viewPages(view.first, count: document.pageCount, size: paging)
            groups = [shown.first...shown.last]
        } else {
            let across = view.displayMode == .twoUpContinuous ? 2 : 1
            groups = stride(from: 1, through: document.pageCount, by: across).map { PdfTurn.row(of: $0, across: across, count: document.pageCount) }
        }
        return groups.compactMap { pages in
            let frames = pages.compactMap { document.page(at: $0 - 1) }.map { view.pageFrame($0, in: scroll) }
            guard let top = frames.map(\.minY).min(), let bottom = frames.map(\.maxY).max() else { return nil }
            return Row(first: pages.lowerBound, pages: pages.count, top: top, bottom: bottom)
        }
    }

    // MARK: - The rule

    /// The first page of the view for a stretch: with one page to a view the page with its middle, with two the pair nearest its start.
    nonisolated static func first(for stretch: Range<Double>, count: Int, size: PageViewSettings.Size) -> Int {
        let page = PdfTurn.perView(size, count: count) > 1 ? stretch.lowerBound.rounded() : ((stretch.lowerBound + stretch.upperBound) / 2).rounded(.down)
        return PdfTurn.viewStart(Int(page) + 1, count: count, size: size)
    }

    /// What of the PDF the sheet shows between two heights of it; nil with no pages.
    nonisolated static func stretch(from top: CGFloat, to bottom: CGFloat, in rows: [Row]) -> Range<Double>? {
        guard let first = at(top, in: rows), let last = at(bottom, in: rows) else { return nil }
        return first..<max(last, first)
    }

    /// The height at which the sheet's view starts at a place of the PDF.
    nonisolated static func top(of at: Double, in rows: [Row]) -> CGFloat? {
        guard let index = rows.lastIndex(where: { Double($0.first - 1) <= at }) ?? rows.indices.first else { return nil }
        let row = rows[index]
        return row.top + (foot(rows, index) - row.top) * CGFloat(min(max((at - Double(row.first - 1)) / Double(row.pages), 0), 1))
    }

    private nonisolated static func at(_ y: CGFloat, in rows: [Row]) -> Double? {
        guard let last = rows.last else { return nil }
        guard let index = rows.indices.first(where: { foot(rows, $0) > y }) else { return Double(last.first - 1 + last.pages) }
        let row = rows[index]
        return Double(row.first - 1) + Double(row.pages) * Double(min(max((y - row.top) / (foot(rows, index) - row.top), 0), 1))
    }

    /// Where a row's part of the sheet ends: where the next begins.
    private nonisolated static func foot(_ rows: [Row], _ index: Int) -> CGFloat {
        max(index + 1 < rows.count ? rows[index + 1].top : rows[index].bottom, rows[index].top + 1)
    }
}
