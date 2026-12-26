import CoreGraphics
import Foundation

/// Where the printed lines of music lie on a PDF's page, read from a picture of it: the notes read from the PDF know which
/// bars its lines have, not where on the paper they are (#1352). A computer's page and a scan a little askew read alike.
enum PdfStaves {
    /// How wide a page is drawn to see its staff lines, in pixels.
    static let width: CGFloat = 800
    /// The upright strips a page is looked at in: a staff line is straight and dark across one, however askew the scan.
    static let strips = 16
    /// How dark a row of a strip is, of 1, where a staff line crosses it, and in how many of the strips there are staves on
    /// one height: a short last line has them in a few.
    static let dark: CGFloat = 0.35
    static let share: CGFloat = 0.3
    /// A staff on fewer of the strips than this may be a title in heavy letters.
    static let across: CGFloat = 0.6
    /// How far apart two lines of one staff are at most, a share of the page's height.
    static let space: CGFloat = 0.006
    /// What is lower than this share of the page's usual staff may be a beam or a rule.
    static let least: CGFloat = 0.6

    /// What looks like a staff: from its top to its bottom, as shares of the page's height, and on how much of the strips.
    struct Stave: Equatable {
        let top: CGFloat
        let bottom: CGFloat
        let across: CGFloat
    }

    /// The staves of a page `grey` (how light each dot is, row after row, `width` to a row) from the top.
    static func staves(_ grey: [UInt8], width: Int) -> [Stave] {
        guard width >= strips, !grey.isEmpty else { return [] }
        let height = grey.count / width, near = max(1, Int((CGFloat(height) * space).rounded()))
        var marked = [Int](repeating: 0, count: height)
        for strip in 0..<strips {
            let columns = strip * width / strips..<(strip + 1) * width / strips
            // The rows within a staff's space of a dark one, each once.
            var covered = 0
            for row in 0..<height {
                let ink = columns.reduce(0) { $0 + 255 - Int(grey[row * width + $1]) }
                guard CGFloat(ink) >= dark * 255 * CGFloat(columns.count) else { continue }
                let end = min(height, row + near + 1)
                for each in max(covered, row - near)..<end { marked[each] += 1 }
                covered = end
            }
        }
        var staves: [Stave] = [], start: Int?
        for row in 0...height {
            let on = row < height && CGFloat(marked[row]) >= share * CGFloat(strips)
            if on, start == nil { start = row }
            guard !on, let begun = start else { continue }
            start = nil
            guard row - begun > 2 * near, let most = marked[begun..<row].max() else { continue }
            staves.append(Stave(top: CGFloat(begun + near) / CGFloat(height), bottom: CGFloat(row - near) / CGFloat(height), across: CGFloat(most) / CGFloat(strips)))
        }
        return staves
    }

    /// The `staves` of a page as its `count` lines of music, from the top staff of each to its lowest: those that come out
    /// even among the lines, a title or a beam left out before a short or a faint staff is; else parted where the page is
    /// whitest. Nil where there are fewer staves than lines.
    static func lines(_ staves: [Stave], count: Int) -> [PdfAhead.Span]? {
        guard count > 0, staves.count >= count else { return nil }
        let usual = staves.map { $0.bottom - $0.top }.sorted()[staves.count / 2]
        let high = staves.filter { $0.bottom - $0.top >= least * usual }
        let ways = [high.filter { $0.across >= across }, high, staves.filter { $0.across >= across }, staves]
        if let even = ways.first(where: { $0.count >= count && $0.count % count == 0 }) {
            let each = even.count / count
            return (0..<count).map { (even[$0 * each].top, even[($0 + 1) * each - 1].bottom) }
        }
        let parted = high.count >= count ? high : staves
        let widest = (1..<parted.count).sorted { parted[$0].top - parted[$0 - 1].bottom > parted[$1].top - parted[$1 - 1].bottom }
        let starts = [0] + widest.prefix(count - 1).sorted()
        return zip(starts, starts.dropFirst() + [parted.count]).map { (parted[$0].top, parted[$1 - 1].bottom) }
    }
}

extension PdfPictures {
    /// Where the `count` lines of music of a page (from 1) lie, as shares of its height; nil where they are not to be seen.
    func lines(ofPage page: Int, count: Int) -> [PdfAhead.Span]? {
        guard let own = size(ofPage: page), own.width > 0, !Task.isCancelled else { return nil }
        let size = CGSize(width: PdfStaves.width, height: (PdfStaves.width * own.height / own.width).rounded())
        guard let picture = drawn(page, size: size, scale: 1)?.cgImage, let grey = PdfAhead.grey(picture) else { return nil }
        return PdfStaves.lines(PdfStaves.staves(grey, width: picture.width), count: count)
    }
}
