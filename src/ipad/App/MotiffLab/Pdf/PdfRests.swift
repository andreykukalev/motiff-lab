import PDFKit
import UIKit

/// A printed line on a PDF's page and its height on the screen (#1352).
struct PdfLineStand: Equatable {
    /// The page, from 1, and the line's middle, a share of the page's height.
    let page: Int
    let middle: CGFloat
    /// Where that middle stands, in the window's points.
    let y: CGFloat
}

/// Where the next view of the pages opens, but for the top of a page.
enum PdfStart: Equatable {
    /// As the musician left them.
    case left(PdfViewState)
    case line(PdfLineStand)

    /// The page, from 1.
    var page: Int {
        switch self {
        case .left(let state): state.page
        case .line(let line): line.page
        }
    }
}

/// Where the pages of a view rest (BarPdfView).
struct PdfRests {
    /// The page to bring under the top strip once the pages are laid out, and how far down it the strip is to rest (0 at its
    /// top).
    var waiting: (page: PDFPage, fraction: CGFloat)?
    /// The height in the window the place waited for is to stand at instead; nil for under the top strip.
    var height: CGFloat?
    /// The page last brought under the top strip, how far down it, and the view's size then.
    var placed: (page: PDFPage, fraction: CGFloat, size: CGSize)?
    /// The zoom and the place across the pages to come back to with the page (PDF | Notes, #511 section 10); nil for none.
    var returning: (zoom: Double?, left: Double)?
}

extension BarPdfView {
    /// Opens where `start` says.
    func open(at start: PdfStart) {
        switch start {
        case .left(let state): comeBack(to: state)
        case .line(let line): stand(on: line)
        }
    }

    /// Brings a line to its height, once the pages are laid out, as near as they reach.
    func stand(on line: PdfLineStand) {
        guard let page = document?.page(at: line.page - 1) else { return }
        if paging != nil { showView(line.page, fraction: line.middle) } else { rest(on: page, at: line.middle) }
        // After it: any other place asked for before the pages are laid out is at no height.
        rests.height = line.y
    }

    /// How far down `page` the top strip rests for the place `fraction` down it to stand at the height asked for, once.
    func underTheStrip(_ page: PDFPage, _ fraction: CGFloat, in scroll: UIScrollView) -> CGFloat {
        guard let height = rests.height, window != nil else { return fraction }
        rests.height = nil
        let down = convert(CGPoint(x: 0, y: height), from: nil).y - PageRest.gap
        return fraction - down / max(pageFrame(page, in: scroll).height, 1)
    }

    /// Whether the musician took the pages from where they were last brought to: turned, scrolled or pinched them.
    var moved: Bool {
        guard let scroll, let placed = rests.placed, rests.waiting == nil else { return false }
        return pair.turned || abs(scroll.contentOffset.y - restOffset(placed.page, at: placed.fraction, in: scroll)) > 1
    }

    /// Whether the pages stand where they begin, brought back there or never moved: the first page from its top, nothing of the next
    /// over it.
    var atStart: Bool {
        guard let scroll, let page = document?.page(at: 0), rests.placed != nil, rests.waiting == nil, ahead == nil, paging == nil || first == 1 else {
            return false
        }
        return abs(scroll.contentOffset.y - restOffset(page, at: 0, in: scroll)) <= 1
    }

    /// Of the lines `parts` of the pages (from 1), as shares of a page's height, the one nearest the middle of the view, by
    /// its number on its page; nil with none.
    func lineInMiddle(of parts: [Int: [PdfAhead.Span]]) -> (stand: PdfLineStand, number: Int)? {
        guard let scroll, window != nil else { return nil }
        let middle = convert(CGPoint(x: 0, y: bounds.midY), to: nil).y
        let lines = parts.flatMap { number, spans -> [(stand: PdfLineStand, number: Int)] in
            guard let page = document?.page(at: number - 1) else { return [] }
            let box = pageFrame(page, in: scroll)
            return spans.enumerated().map { index, span in
                let share = (span.top + span.bottom) / 2
                let y = scroll.convert(CGPoint(x: 0, y: box.minY + share * box.height), to: nil).y
                return (PdfLineStand(page: number, middle: share, y: y), index)
            }
        }
        return lines.min { (abs($0.stand.y - middle), $0.stand.page) < (abs($1.stand.y - middle), $1.stand.page) }
    }
}

extension PdfController {
    /// Whether the musician took the pages from where they were opened (`BarPdfView.moved`).
    var moved: Bool { (view as? BarPdfView)?.moved ?? false }

    /// Whether the pages stand at their beginning (`BarPdfView.atStart`).
    var atStart: Bool { (view as? BarPdfView)?.atStart ?? false }

    /// Where the pages are now, to open them there again; nil before they are laid out.
    var place: PdfViewState? { (view as? BarPdfView)?.viewState() }

    /// The pages whose lines may be the one in view: every page in view while they scroll, else the first, as the notes' view
    /// begins with it.
    var pagesToRead: ClosedRange<Int> { rows == nil ? page...page : inView }

    /// The line in the middle of the view (`BarPdfView.lineInMiddle`).
    func lineInMiddle(of parts: [Int: [PdfAhead.Span]]) -> (stand: PdfLineStand, number: Int)? {
        (view as? BarPdfView)?.lineInMiddle(of: parts)
    }
}
