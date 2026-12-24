import PDFKit
import UIKit

/// Pictures of a PDF's pages: the printed page alone, drawn off the main thread one after another as they are asked for;
/// the small ones of the list of them all are kept while there is memory. Core Graphics draws them from the document itself, so the
/// marks PDFKit's view lays on its pages are never read here.
actor PdfPictures {
    /// A document that is only read, which Core Graphics allows from any thread.
    private struct Source: @unchecked Sendable {
        let document: CGPDFDocument
    }

    private let source: Source
    private let made = NSCache<NSNumber, UIImage>()
    private var bands: [Int: [PdfAhead.Span]] = [:]

    init?(_ document: PDFDocument) {
        guard let read = document.documentRef else { return nil }
        source = Source(document: read)
    }

    /// The page's picture (from 1), `size` points big at `scale`; nil for no such page, and once nobody waits for it.
    func picture(_ page: Int, size: CGSize, scale: CGFloat) -> UIImage? {
        let key = NSNumber(value: page)
        if let kept = made.object(forKey: key), kept.size == size { return kept }
        guard !Task.isCancelled, let picture = drawn(page, size: size, scale: scale) else { return nil }
        made.setObject(picture, forKey: key)
        return picture
    }

    /// A page's own size, as it shows.
    func size(ofPage page: Int) -> CGSize? {
        source.document.page(at: page).map { PdfTurn.shown($0.getBoxRect(.cropBox).size, rotation: Int($0.rotationAngle)) }
    }

    /// The bands of ink of a page, read from a small picture of it once.
    func bands(ofPage page: Int) -> [PdfAhead.Span] {
        if let kept = bands[page] { return kept }
        guard let own = size(ofPage: page), own.width > 0 else { return [] }
        let size = CGSize(width: PdfAhead.inkWidth, height: (PdfAhead.inkWidth * own.height / own.width).rounded())
        let read = drawn(page, size: size, scale: 1)?.cgImage.map { PdfAhead.inkSpans(PdfAhead.inkRows($0)) } ?? []
        bands[page] = read
        return read
    }

    /// The page drawn on white, `size` points big at `scale`; nil for no such page.
    func drawn(_ page: Int, size: CGSize, scale: CGFloat) -> UIImage? {
        guard let drawn = source.document.page(at: page), size.width > 0, size.height > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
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
    }
}

extension PdfPictures {
    /// A page (from 1) of the PDF kept in a `piece` with notes, `width` points wide, as a data URL for the page of the
    /// notes; nil for no such page. Read from music-core and drawn off the main thread.
    static func url(ofPage page: Int, in piece: Int32, width: CGFloat) async -> String? {
        let pictures = await MusicCore.run { () -> PdfPictures? in
            let object = facadeObject(PieceCore(piece: piece).send(.sourcesPdf))
            return (object?["pdf"] as? String).flatMap { Data(base64Encoded: $0) }.flatMap(PDFDocument.init(data:)).flatMap(PdfPictures.init)
        }
        guard let pictures, let own = await pictures.size(ofPage: page), own.width > 0 else { return nil }
        let size = CGSize(width: width, height: (width * own.height / own.width).rounded())
        let picture = await pictures.picture(page, size: size, scale: 2)?.jpegData(compressionQuality: 0.8)
        return picture.map { "data:image/jpeg;base64," + $0.base64EncodedString() }
    }
}
