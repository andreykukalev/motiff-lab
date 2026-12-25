import CoreGraphics
import UIKit

/// The white at the left and right of a PDF's pages, which goes past the room's edges beside a panel where the page would
/// else be made smaller for it (kit rules, «PDF: все состояния», «Рядом с боковой панелью», PD-13).
enum PdfWhites {
    /// What stays white between the print and the room's edge.
    static let gap = PolkaSpace.sm

    /// The darkness from which a dot of a page's small picture is print, of 255: a grey scan's paper is not white itself.
    static let dark = 40

    /// How much white there is at the narrower side of a page's `picture`, as a share of its width; nil for a page with
    /// nothing on it. The least of the two sides, so the page stands in the room's middle as every page does.
    static func narrower(_ picture: CGImage) -> CGFloat? {
        let width = picture.width, height = picture.height
        guard let grey = PdfAhead.grey(picture) else { return nil }
        let printed = { (column: Int) in (0..<height).contains { 255 - Int(grey[$0 * width + column]) >= dark } }
        guard let first = (0..<width).first(where: printed), let last = (0..<width).last(where: printed) else { return nil }
        return CGFloat(min(first, width - 1 - last)) / CGFloat(width)
    }

    /// How much larger than `whole` (PDFKit's zoom for the whole page) a page may show for its print to reach across the `room`
    /// with the `white` of each side past its edges: never smaller than whole, nor higher than the room with what PDFKit lays
    /// round a page, twice its `margins` (`PdfTurn.widthFit`).
    static func grown(whole: CGFloat, page: CGSize, room: CGSize, margins: UIEdgeInsets, white: CGFloat) -> CGFloat {
        guard white > 0, white < 0.5, whole > 0, page.width > 0, page.height > 0 else { return 1 }
        let across = (room.width - 2 * gap) / (page.width * whole * (1 - 2 * white))
        let high = room.height / ((page.height + 2 * (margins.top + margins.bottom)) * whole)
        return max(1, min(across, high))
    }
}

extension PdfPictures {
    /// The least white at the side of any page, so that no page's print goes past the edge and every page has one size; 0 with
    /// none, and once nobody waits for it.
    func whites() -> CGFloat {
        var least: CGFloat?
        for page in 1...max(1, count) {
            guard !Task.isCancelled else { return 0 }
            if let white = autoreleasepool(invoking: { small(page).flatMap(PdfWhites.narrower) }) { least = min(least ?? white, white) }
            if least == 0 { return 0 }
        }
        return least ?? 0
    }
}

extension BarPdfView {
    /// A page whose white sides are past the room's edges stands in the room's middle: a finger that turns it, or that did not
    /// go far enough to, takes it nowhere across. Pinched larger or smaller it moves as far as it reaches, as every page.
    func holdMiddle() {
        guard let scroll else { return }
        let chosen = fitted
        let held = paging == .page && enlarged == 1 && chosen > 0 && abs(scaleFactor - chosen) <= chosen * 0.01
        let past = held ? max(0, (scroll.contentSize.width - scroll.bounds.width) / 2) : 0
        guard past > 0 || scroll.contentInset.left < 0 else { return }
        (scroll.contentInset.left, scroll.contentInset.right) = (-past, -past)
    }
}
