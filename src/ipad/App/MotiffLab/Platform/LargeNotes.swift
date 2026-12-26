import Foundation

/// The card the place alone stands large on, as the score's page gives it (`focus`, `cardLayout`;
/// Scripts/score/ipad-page/page-card.ts): Verovio's options for it, as JSON, and its room in the page's pixels.
struct CardLayout: Equatable, Sendable {
    let options: String
    let width: Double
    let height: Double
    /// The page, in Verovio's units, on which the notes are as large as on the piece's own pages: a wider one would show
    /// them smaller.
    let widest: Double
}

extension CardLayout {
    /// Read from the page's answer or message; nil for one without room.
    init?(_ told: Any?) {
        guard let fields = told as? [String: Any], let options = fields["options"] as? [String: Any], let room = fields["room"] as? [String: Any] else { return nil }
        func size(_ key: String) -> Double? { (room[key] as? NSNumber)?.doubleValue }
        guard let width = size("width"), let height = size("height"), let widest = size("widest"), width > 0, height > 0, widest > 0 else { return nil }
        self.init(options: facadeRequest(options), width: width, height: height, widest: widest)
    }
}

/// How large the place's notes are to be: as the app fits them to the screen («Авто»), or held at a scale, in pixels for
/// one of Verovio's units.
enum LargeSize: Equatable, Sendable {
    case auto
    case held(Double)
}

/// The sizes a place's notes can have, from the smallest: each number of lines, with the narrowest page its bars stand on
/// as wide as by themselves. The smallest are not smaller than the piece's own notes, the largest have one bar in a line.
struct LargeLines: Sendable {
    struct Size: Equatable, Sendable {
        /// The bars the lines begin with, from 0.
        let starts: [Int]
        /// The page's width, its sides with it.
        let width: Double
    }

    let sizes: [Size]

    /// The next size is at least this much larger: less is not seen.
    private static let step = 1.05

    init(_ bars: BarWidths, sides: Double, widest: Double) {
        var all = [Self.parted(bars, within: .infinity)]
        while let last = all.last {
            let next = Self.parted(bars, within: last.line - 1)
            guard next.line < last.line else { break }
            // Of the ways to part the bars into as many lines, the one with the shortest longest line.
            if next.starts.count == last.starts.count { all.removeLast() }
            all.append(next)
        }
        var sizes: [Size] = []
        for lines in all where lines.line + sides <= widest {
            let width = lines.line + sides
            if let last = sizes.last, last.width < width * Self.step { continue }
            sizes.append(Size(starts: lines.starts, width: width))
        }
        // Below them the piece's own size, unless one line holds the place already.
        if let first = sizes.first, first.starts.count > 1, first.width * Self.step < widest {
            sizes.insert(Size(starts: first.starts, width: widest), at: 0)
        }
        // A bar wider than the page by itself is pressed on it, as it is on the piece's own.
        self.sizes = sizes.isEmpty ? all.suffix(1).map { Size(starts: $0.starts, width: widest) } : sizes
    }

    /// The bars put into lines one after another, each line as long as `most` lets it, and the longest line.
    private static func parted(_ bars: BarWidths, within most: Double) -> (starts: [Int], line: Double) {
        var starts: [Int] = []
        var line = 0.0
        var longest = 0.0
        for (number, bar) in bars.bars.enumerated() {
            if !starts.isEmpty, line + bar.width <= most {
                line += bar.width
            } else {
                starts.append(number)
                // The first bar of all has the opening in its own width.
                line = bar.width + (number == 0 ? 0 : bars.opening)
            }
            longest = max(longest, line)
        }
        return (starts, longest)
    }

    /// The size with the fewest lines that stands on a page `width` wide.
    func size(on width: Double) -> Size? {
        sizes.first { $0.width <= width + 0.5 } ?? sizes.last
    }
}

/// «Ноты крупно» (kit's behaviour, 2.0 build 1.30; canvas IN-11): the place alone, on as many lines as fill the screen over
/// the shelf, so that its notes are as large as they can be with the whole place in view. A place too long for that has the
/// size of the piece's own notes and scrolls.
struct LargeNotes: Sendable {
    /// What a scale shows, for the buttons that change it.
    struct Fit: Equatable, Sendable {
        let scale: Double
        let lines: Int
        /// The next scales either way; nil at the end.
        let smaller: Double?
        let larger: Double?
    }

    let engraving: Engraving
    let fit: Fit

    /// The place's `notation` laid out on `card`. Call it through `MusicCore.run`.
    static func engrave(_ notation: Engraver.Notation, on card: CardLayout, size: LargeSize, language: String) -> Result<LargeNotes, EngraveError> {
        guard let large = LargeSheet(notation, card: card)?.engraved(size) else { return .failure(EngraveError(.notLaidOut, language: language)) }
        return .success(large)
    }
}

/// A place being laid out for its card: one toolkit draws it on one page after another until the best is found, a few
/// hundredths of a second for a phrase.
private struct LargeSheet {
    /// A page chosen: its lines, its width and the room between its lines (`spacingSystem`).
    struct Page {
        let size: LargeLines.Size
        var width: Double
        var gap: Int
    }

    private let notation: Engraver.Notation
    private let card: CardLayout
    private let options: [String: Any]
    private let lines: LargeLines
    private let engraver = Engraver()

    /// Verovio's units in one of its own `spacingSystem`.
    private static let unit = 9.0
    /// The most `spacingSystem` that lines are set apart by to fill the screen: farther they are not read as one piece.
    private static let widestGap = 30
    /// More lines that fill the screen are taken over fewer that do not where the notes are nearly as large.
    private static let nearly = 0.85
    /// The part of the screen the notes are fitted to, so that a rounded pixel never makes them scroll.
    private static let filled = 0.995
    /// Sizes nearer than this are one.
    private static let same = 1.03

    init?(_ notation: Engraver.Notation, card: CardLayout) {
        guard let options = facadeObject(card.options) else { return nil }
        self.notation = notation
        self.card = card
        self.options = options
        let line: [String: Any] = ["breaks": "none", "adjustPageWidth": true]
        engraver.setOptions(facadeRequest(options.merging(line) { _, new in new }))
        guard engraver.load(notation.unbroken) else { return nil }
        let bars = BarWidths(page: engraver.svg(page: 1))
        guard !bars.bars.isEmpty else { return nil }
        let sides = ["pageMarginLeft", "pageMarginRight"].reduce(0.0) { $0 + ((options[$1] as? NSNumber)?.doubleValue ?? 0) }
        lines = LargeLines(bars, sides: sides, widest: card.widest)
    }

    func engraved(_ size: LargeSize) -> LargeNotes? {
        guard let page = chosen(size), draw(page) else { return nil }
        let pages = (1...max(engraver.pageCount, 1)).map { engraver.svg(page: $0) }
        return LargeNotes(engraving: notation.engraving(Engraving(pages: pages, timemap: engraver.timemap())), fit: fit(of: page))
    }

    private func chosen(_ size: LargeSize) -> Page? {
        guard case .held(let scale) = size else { return fitted() }
        // The place's own bounds: another place held the scale before.
        guard let first = lines.sizes.first, let last = lines.sizes.last else { return nil }
        let width = min(max(card.width / scale, last.width), first.width)
        return lines.size(on: width).map { Page(size: $0, width: width, gap: gap) }
    }

    /// The page on which the notes are largest with the whole place in view; the smallest size where none shows it whole.
    private func fitted() -> Page? {
        var best: Page?
        for size in lines.sizes {
            var page = Page(size: size, width: size.width, gap: gap)
            guard draw(page), let height = drawnHeight(of: page) else { return nil }
            let room = card.height * Self.filled
            // The width of a page as high as the room, on which these lines go in whole.
            let whole = card.width * height / room
            page.width = max(size.width, whole)
            let left = room * page.width / card.width - height
            if size.starts.count > 1 {
                page.gap = max(gap, min(Self.widestGap, gap + Int(left / Double(size.starts.count - 1) / Self.unit)))
            }
            if page.width <= card.widest, page.width * Self.nearly <= best?.width ?? .infinity { best = page }
            // Its lines fill the height: more of them are only smaller.
            if whole >= size.width { break }
        }
        return best ?? lines.sizes.first.map { Page(size: $0, width: $0.width, gap: gap) }
    }

    /// The room between lines the card's options have.
    private var gap: Int { (options["spacingSystem"] as? NSNumber)?.intValue ?? 0 }

    private func draw(_ page: Page) -> Bool {
        let one = page.size.starts.count == 1
        let changed: [String: Any] = [
            "adjustPageWidth": false, "pageWidth": Int(page.width.rounded(.up)), "spacingSystem": page.gap, "breaks": one ? "none" : "encoded",
        ]
        engraver.setOptions(facadeRequest(options.merging(changed) { _, new in new }))
        return engraver.load(notation.parted(at: page.size.starts))
    }

    /// How high the page drawn last is, in Verovio's units: its own scale is not in its width.
    private func drawnHeight(of page: Page) -> Double? {
        Engraver.viewBox(engraver.svg(page: 1)).map { $0.height / $0.width * page.width }
    }

    private func fit(of page: Page) -> LargeNotes.Fit {
        let scale = card.width / page.width
        let scales = lines.sizes.map { card.width / $0.width }
        return LargeNotes.Fit(scale: scale, lines: page.size.starts.count, smaller: scales.last { $0 * Self.same < scale }, larger: scales.first { $0 > scale * Self.same })
    }
}
