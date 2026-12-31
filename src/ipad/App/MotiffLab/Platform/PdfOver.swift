import PDFKit

/// What the app draws over a PDF's pages, as PDFKit's provider of the views there (`PDFView.pageOverlayViewProvider`): a picture of a
/// page asks it for its part.
@MainActor
protocol PdfOver: PDFPageOverlayViewProvider {
    /// The pages are shown at another size or stand at another place.
    func placed()
    /// Whether anything lies over the page.
    func lies(on page: PDFPage) -> Bool
    /// Draws it over the page shown whole, `size` big.
    func draw(over page: PDFPage, size: CGSize, in context: CGContext)
}
