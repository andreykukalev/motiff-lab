import PDFKit
import UIKit

/// The next page's top as it shows over a page: where the two part (`line`, a share of the page's height), its picture down
/// to there, and the size of the page on the screen that it was drawn for.
struct PdfHalf {
    let line: CGFloat
    let size: CGSize
    let picture: UIImage

    /// Whether it was drawn for such a page, a rounding away: over another it would be blurred or cut elsewhere.
    func fits(_ other: CGSize) -> Bool {
        abs(size.width - other.width) < 1 && abs(size.height - other.height) < 1
    }
}

extension PdfPictures {
    /// The top of the page after `page` for `page` shown `size` points big; nil where nothing parts it uncut, or the two pages
    /// have other proportions: it turns whole. `own`: PDFKit's picture of the next page, where the PDF has marks on it that
    /// Core Graphics does not draw.
    func half(after page: Int, size: CGSize, scale: CGFloat, own: UIImage?) -> PdfHalf? {
        guard let this = self.size(ofPage: page), let next = self.size(ofPage: page + 1),
              abs(this.width * next.height / (this.height * next.width) - 1) < PdfAhead.alike,
              let line = PdfAhead.halfLine(bands(ofPage: page), top: 0, bottom: 1),
              let cut = PdfAhead.aheadCut(bands(ofPage: page + 1), line: line),
              !Task.isCancelled, let whole = own ?? drawn(page + 1, size: size, scale: scale) else { return nil }
        return PdfHalf(line: line, size: size, picture: PdfAhead.top(of: whole, cut: cut, line: line))
    }
}

/// The halves made ready off the main thread while a page is at rest, for it and for the one after it, so a turn only shows
/// one (docs/performance.md). A page left before its half is ready turns whole.
@MainActor
final class PdfHalves {
    private var source: (document: PDFDocument, pictures: PdfPictures)?
    /// By the page they show over, from 1.
    private var ready: [Int: PdfHalf] = [:]
    /// Those being made; the tests await it.
    private(set) var making: Task<Void, Never>?

    /// The half ready for `page` shown `size` big.
    func half(over page: Int, size: CGSize) -> PdfHalf? {
        ready[page].flatMap { $0.fits(size) ? $0 : nil }
    }

    /// Makes the halves for `page`, at rest on the screen `size` big, and for the next, and lets go of the others. Changes
    /// `ready` once each is made.
    /// `over`: what lies over the pages.
    func make(from page: Int, of document: PDFDocument, over: PdfOver?, size: CGSize, scale: CGFloat) {
        making?.cancel()
        if source?.document !== document {
            source = PdfPictures(document).map { (document, $0) }
            ready = [:]
        }
        guard let pictures = source?.pictures else { return }
        let pages = [page, page + 1].filter { $0 < document.pageCount }
        ready = ready.filter { pages.contains($0.key) && $0.value.fits(size) }
        making = Task { [weak self] in
            for page in pages where self?.ready[page] == nil {
                let next = document.page(at: page)
                let own = next.flatMap { Self.marked($0, over, size: size) }
                let half = await pictures.half(after: page, size: size, scale: scale, own: own)
                guard !Task.isCancelled else { return }
                self?.ready[page] = half
            }
        }
    }

    /// PDFKit's picture of a page with marks on it, and what lies `over` it; nil for a page with none.
    private static func marked(_ page: PDFPage, _ over: PdfOver?, size: CGSize) -> UIImage? {
        // Links have no look of their own, and the pages in view have none (`takeLinksOff`).
        let covered = over?.lies(on: page) == true
        guard covered || page.annotations.contains(where: { $0.type != "Link" }) else { return nil }
        let printed = page.thumbnail(of: size, for: .cropBox)
        guard covered else { return printed }
        return UIGraphicsImageRenderer(size: size).image { renderer in
            printed.draw(in: CGRect(origin: .zero, size: size))
            over?.draw(over: page, size: size, in: renderer.cgContext)
        }
    }
}

extension BarPdfView {
    /// Whether the half page ahead comes before a turn: only where the player keeps it on, with one page on the screen, whole.
    private var aheadComes: Bool { aheadOn && paging == .page && enlarged == 1 }

    /// Where the first page of the view lies in it, in the screen's points.
    private var sheet: CGRect? {
        document?.page(at: first - 1).map { convert($0.bounds(for: displayBox), from: $0) }
    }

    /// The pages at rest: what shows over them before the next turns is made ready (`halves`).
    func makeAhead() {
        guard aheadComes, !zoomed, let document, let sheet else { return }
        halves.make(from: first, of: document, over: pageOverlayViewProvider as? PdfOver, size: sheet.size, scale: traitCollection.displayScale)
    }

    /// What of the next page shows over the one in view first; nil: it turns whole, zoomed in by a pinch too (E-score-24).
    func aheadPart() -> PdfHalf? {
        guard aheadComes, !zoomed, let sheet else { return nil }
        return halves.half(over: first, size: sheet.size)
    }

    /// Shows the next page's top half over the page down to `part`'s line, cut where its ink parts above the line
    /// (PdfAheadView). No stroke begins on it (`aheadCovers`, PdfController.attachTurns); a touch of it is one of the paper,
    /// as anywhere on the page (`BarPdfView.paper`).
    func showAhead(_ part: PdfHalf) {
        hideAhead()
        guard let sheet, let host = documentView else { return }
        let scale = max(host.convert(CGRect(x: 0, y: 0, width: 1, height: 1), to: self).height, 0.01)
        let half = PdfAheadView(part.picture, over: sheet, width: bounds.width, line: part.line, page: first, scale: scale)
        half.center = host.convert(CGPoint(x: bounds.midX, y: sheet.minY + half.bounds.height / 2), from: self)
        host.addSubview(half)
        ahead = half
    }

    /// The page shown whole again.
    func hideAhead() {
        ahead?.removeFromSuperview()
        ahead = nil
    }

    /// Whether a point in this view lies on the next page's top half shown over the page.
    func aheadCovers(_ point: CGPoint) -> Bool {
        guard let ahead, let host = ahead.superview else { return false }
        return ahead.frame.contains(host.convert(point, from: self))
    }
}
