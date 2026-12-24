import PDFKit
import UIKit

/// The half page ahead on a PDF (v1.7 e-5): where the halves of a page part, how far down the next page shows, and where the
/// ink of a page lies, as no systems are known on it. The rules are the notes' (Scripts/score/page-turn.ts: `halfLine`,
/// `aheadCut`, `aheadStep`), as PdfTurn's are; the same case table keeps the two the same.
enum PdfAhead {
    /// What a page holds from top to bottom (page-turn.ts `Span`): here its bands of ink, as shares of its height.
    typealias Span = (top: CGFloat, bottom: CGFloat)

    /// A band of ink thinner than this share of the page's height is no system (a page number, a rule, a speck): it is
    /// dropped before the gaps are taken, so the line lands in the gap between systems nearest the middle.
    static let thinBand: CGFloat = 0.01

    /// Where the halves of a page from `top` to `bottom` part, between its `spans`: the middle of the gap nearest the page's
    /// middle; nil where nothing parts (the page turns whole).
    static func halfLine(_ spans: [Span], top: CGFloat, bottom: CGFloat) -> CGFloat? {
        let middle = (top + bottom) / 2
        return zip(spans, spans.dropFirst()).filter { $0.1.top > $0.0.bottom }.map { ($0.0.bottom + $0.1.top) / 2 }
            .min { abs($0 - middle) < abs($1 - middle) }
    }

    /// How far down the next page shows above the `line`: to the middle of the gap after the last of its `spans` that ends
    /// above the line, no lower than the line, so nothing shows cut; the line itself when none reaches it. Nil where one
    /// crosses the line and none ends above it: the half would cut through it, so the page turns whole.
    static func aheadCut(_ spans: [Span], line: CGFloat) -> CGFloat? {
        guard let last = spans.lastIndex(where: { $0.bottom <= line }) else {
            return spans.contains { $0.top < line && $0.bottom > line } ? nil : line
        }
        guard last + 1 < spans.count else { return line }
        return min(line, (spans[last].bottom + spans[last + 1].top) / 2)
    }

    /// A «forward» (`by` 1) or a «back» (-1) with the half page ahead: forward first shows the next page's top half where it
    /// may (`ahead`), then the next page whole (`turn` 1); back from the half shows the page whole again (E-score-20).
    static func aheadStep(half: Bool, by: Int, ahead: Bool) -> (half: Bool, turn: Int) {
        if by > 0 { return half || !ahead ? (false, 1) : (true, 0) }
        if by < 0 { return half ? (false, 0) : (false, -1) }
        return (half, 0)
    }

    /// The bands of ink of a page from each row's share of ink (`rows`, top first, `inkRows`): the runs of rows darker than
    /// `ink`, as shares of the page's height, but those thinner than `thinBand`.
    static func inkSpans(_ rows: [CGFloat], ink: CGFloat = 0.01) -> [Span] {
        let count = CGFloat(rows.count)
        var spans: [Span] = []
        var start: Int?
        // A blank row after the last ends a band that reaches the page's foot.
        for (index, share) in (rows + [0]).enumerated() {
            if share > ink, start == nil { start = index }
            if share <= ink, let begun = start {
                spans.append((CGFloat(begun) / count, CGFloat(index) / count))
                start = nil
            }
        }
        return spans.filter { $0.bottom - $0.top >= thinBand }
    }

    /// Each row's share of ink on `page` drawn `width` pixels across on white, top row first: where its ink lies. The share
    /// is the row's mean darkness, which smoothing keeps however the picture is scaled (PDFKit draws the thumbnail at the
    /// screen's scale), where a count of dark pixels loses the staff lines once they are drawn thinner than a pixel.
    static func inkRows(_ page: PDFPage, box: PDFDisplayBox, width: Int = 240) -> [CGFloat] {
        let size = PdfTurn.shown(page.bounds(for: box).size, rotation: page.rotation)
        guard size.width > 0, size.height > 0 else { return [] }
        let height = max(1, Int((CGFloat(width) * size.height / size.width).rounded()))
        guard let image = page.thumbnail(of: CGSize(width: width, height: height), for: box).cgImage,
              let context = CGContext(
                  data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
              ) else { return [] }
        let all = CGRect(x: 0, y: 0, width: width, height: height)
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(all)
        context.draw(image, in: all)
        guard let data = context.data else { return [] }
        let pixels = data.bindMemory(to: UInt8.self, capacity: width * height)
        return (0..<height).map { row in
            CGFloat((0..<width).reduce(0) { $0 + 255 - Int(pixels[row * width + $1]) }) / CGFloat(255 * width)
        }
    }

    /// The top of a page's picture down to `line` (a share of its height), the page cut at `cut` above it and its own paper,
    /// the row at the cut, carried down to the line.
    static func top(of image: UIImage, cut: CGFloat, line: CGFloat) -> UIImage {
        let size = CGSize(width: image.size.width, height: image.size.height * line)
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let shown = image.size.height * min(cut, line)
            context.cgContext.saveGState()
            context.cgContext.clip(to: CGRect(x: 0, y: 0, width: size.width, height: shown))
            image.draw(at: .zero)
            context.cgContext.restoreGState()
            guard size.height > shown, let picture = image.cgImage else { return }
            let row = min(picture.height - 1, Int(shown * image.scale))
            if let paper = picture.cropping(to: CGRect(x: 0, y: row, width: picture.width, height: 1)) {
                UIImage(cgImage: paper).draw(in: CGRect(x: 0, y: shown, width: size.width, height: size.height - shown))
            }
        }
    }
}
