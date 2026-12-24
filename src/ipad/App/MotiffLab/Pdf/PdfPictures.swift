import PDFKit
import UIKit

/// Small pictures of a PDF's pages for the list of them all: the printed page alone, drawn off the main thread one after
/// another as they are asked for and kept while there is memory. Core Graphics draws them from the document itself, so the
/// marks PDFKit's view lays on its pages are never read here.
actor PdfPictures {
    /// A document that is only read, which Core Graphics allows from any thread.
    private struct Source: @unchecked Sendable {
        let document: CGPDFDocument
    }

    private let source: Source
    private let made = NSCache<NSNumber, UIImage>()

    init?(_ document: PDFDocument) {
        guard let read = document.documentRef else { return nil }
        source = Source(document: read)
    }

    /// The page's picture (from 1), `size` points big at `scale`; nil for no such page, and once nobody waits for it.
    func picture(_ page: Int, size: CGSize, scale: CGFloat) -> UIImage? {
        let key = NSNumber(value: page)
        if let kept = made.object(forKey: key), kept.size == size { return kept }
        guard !Task.isCancelled, let drawn = source.document.page(at: page), size.width > 0, size.height > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let picture = UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let context = renderer.cgContext, box = drawn.getBoxRect(.cropBox)
            let shown = PdfTurn.shown(box.size, rotation: Int(drawn.rotationAngle))
            context.setFillColor(gray: 1, alpha: 1)
            context.fill(CGRect(origin: .zero, size: size))
            // The PDF's own room, its foot at 0; its drawing transform never enlarges, so the page is laid at its size.
            context.translateBy(x: 0, y: size.height)
            context.scaleBy(x: size.width / shown.width, y: -size.height / shown.height)
            context.concatenate(drawn.getDrawingTransform(.cropBox, rect: CGRect(origin: .zero, size: shown), rotate: 0, preserveAspectRatio: true))
            context.clip(to: box)
            context.drawPDFPage(drawn)
        }
        made.setObject(picture, forKey: key)
        return picture
    }
}
