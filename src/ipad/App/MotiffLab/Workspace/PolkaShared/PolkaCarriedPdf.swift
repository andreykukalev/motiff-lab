import PDFKit
import SwiftUI

/// A PDF's pages as the screen's frame carries them: PDFKit fits them to the room by itself, the page under the bar is the one followed.
@MainActor
final class PolkaCarriedPdf: PolkaCarriedNotes {
    let view: UIView
    private let pdf: BarPdfView
    private let page: PDFPage
    private var stood: (at: CGRect, size: CGSize)?
    /// So many frames are waited for another room at most.
    private static let framesMost = 10

    /// Nil while no pages show.
    init?(_ controller: PdfController) {
        guard controller.page > 0, let pdf = controller.view as? BarPdfView, let page = controller.document?.page(at: controller.page - 1) else { return nil }
        (view, self.pdf, self.page) = (pdf, pdf, page)
    }

    private var box: CGRect { pdf.convert(page.bounds(for: pdf.displayBox), from: page) }

    func leave() { stood = (box, pdf.bounds.size) }

    func arrive() async -> PolkaPageMove? {
        guard let stood else { return nil }
        for _ in 0..<Self.framesMost where pdf.bounds.size == stood.size { try? await Task.sleep(for: PolkaFrameMotion.frame) }
        // The page is brought to its place a pass after it is fitted (BarPdfView `layoutSubviews`).
        try? await Task.sleep(for: PolkaFrameMotion.frame * 2)
        return box.intersects(pdf.bounds) ? PolkaPageMove(from: stood.at, to: box) : nil
    }
}
