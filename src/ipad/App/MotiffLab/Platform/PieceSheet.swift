import Foundation

/// How wide the lines of a piece are with its bars dense and with them even (`BarWidths`).
struct LineWidths: Equatable, Sendable {
    let dense: BarWidths.Lines
    let even: BarWidths.Lines

    /// The least width that keeps the notes apart with the bars as even as `evenness` says.
    func least(at evenness: Double) -> Double { dense.least + evenness * (even.least - dense.least) }
}

/// The page a piece's notes are laid out on, in Verovio's units: a tenth of a millimetre on the page of 2100, where a staff
/// is 72 high. It is made for the iPad upright and is the same however the iPad is held: a turn, a panel or a pinch only
/// shows it larger or smaller.
struct PieceSheet: Equatable, Sendable {
    /// Who parts the lines and the pages: Verovio both, the piece the lines, or the piece both.
    enum Breaks: String, Sendable {
        case auto, line, encoded
    }

    /// The usual page: as wide as gives Für Elise its 19 lines (Andrei, 2026-12-25), and the page 1.27 had, on which the
    /// notes read before the app kept their lines stood.
    static let usualWidth = 1900
    static let formerWidth = 2100
    /// The narrowest and the widest page for a number of bars in a line: on the one the notes are twice as large as on the
    /// page of 1.27, on the other as small as there.
    static let narrowest = 1050
    static let widest = formerWidth
    /// Room at the top and the foot of a page, and at its sides, as `Engraver.a4Leland` has it.
    static let margin = 150
    static let foot = 200
    static let staff = 72.0
    /// A PDF's sides: its page is A4's 210 mm wide where that leaves each side one to two centimetres.
    static let paperWidth = 210.0
    static let paperSides = 20.0...40.0
    /// The least room between two lines, in Verovio's units (`unit` of the page's to one): as `Engraver.a4Leland` has it, and
    /// on a page whose lines do not fit with it.
    static let lineGap = 14
    static let leastLineGap = 4
    static let unit = 9

    private(set) var width: Int
    private(set) var height: Int
    private(set) var sides = PieceSheet.margin
    private(set) var gap = PieceSheet.lineGap
    let breaks: Breaks
    /// How even the bars are: 1 for «Ровные» as far as they go, by their length, 0 for «Плотные», by their notes.
    var evenness = 1.0

    /// The sheet of a piece's lines, `measured` where they are of a number of bars.
    init(_ lines: LinesAnswer, measured: LineWidths? = nil) {
        breaks = lines.settled ? .encoded : lines.starts.isEmpty ? .auto : .line
        switch lines.choice {
        case .source:
            if let size = lines.size {
                let unit = Self.staff / size.staff
                let paper = min(max(Self.paperWidth, size.line + Self.paperSides.lowerBound), size.line + Self.paperSides.upperBound)
                width = Int((paper * unit).rounded())
                sides = Int(((paper - size.line) / 2 * unit).rounded())
            } else {
                width = Self.usualWidth
            }
        case .now:
            width = Self.formerWidth(at: lines.former)
        case .bars:
            width = measured.map(Self.width) ?? Self.widest
        case .usual:
            width = Self.usualWidth
        }
        height = Self.height(of: width)
    }

    /// The page a version before 1.28 showed the notes of `lines` on, larger than usual, `stretch` as wide as across the screen
    /// (`FormerView`): Verovio parts it itself. Nil for notes whose size it did not change.
    init?(former lines: LinesAnswer, stretch: Double, spacing: LinesAnswer.Spacing) {
        guard let percent = lines.former else { return nil }
        breaks = .auto
        width = Self.formerWidth(at: percent, stretch: stretch)
        height = Self.height(of: width)
        evenness = spacing == .even ? 1 : 0
    }

    private static func formerWidth(at percent: Int?, stretch: Double = 1) -> Int {
        Int(Double(formerWidth * 100) * stretch / Double(max(percent ?? 100, 1)))
    }

    /// Whether a page keeps the notes of lines `least` wide at the least apart, as large as they must be to be read.
    static func holds(least: Double) -> Bool { needed(least) <= widest }

    private static func needed(_ line: Double) -> Int { Int((line + Double(2 * margin)).rounded(.up)) }

    /// How wide the page for lines of a number of bars is, the same for «Ровные» and «Плотные»: the middle line stands on it
    /// as it does by itself, the notes of every line keep apart with bars at least half as even as they can be, and the notes
    /// are neither larger nor smaller than a page may have them.
    private static func width(for lines: LineWidths) -> Int {
        min(widest, max(narrowest, min(needed(lines.dense.natural), usualWidth), needed(lines.least(at: 0.5))))
    }

    /// How long its lines are.
    var line: Double { Double(width - 2 * sides) }

    /// How even the bars of these lines may be on it, no notes touching: the most of a few steps.
    func evenness(of lines: LineWidths) -> Double {
        [1, 0.75, 0.5, 0.25].first { lines.least(at: $0) <= line } ?? 0
    }

    /// How high a sheet `width` wide is, in A4's shape.
    private static func height(of width: Int) -> Int { Int((Double(width) * 297 / 210).rounded()) }

    /// Verovio's options for it.
    var options: String {
        Engraver.a4(evenness: evenness, changed: [
            "pageWidth": width, "pageHeight": height, "pageMarginLeft": sides, "pageMarginRight": sides, "spacingSystem": gap, "breaks": breaks.rawValue,
        ])
    }

    /// The sheet on which these pages fit, laid out on this one; nil when they do. The piece parts its own pages, so one
    /// with more lines than the sheet holds runs over its foot: the lines come closer, and every page grows by what is
    /// left (none of nine PDFs tried, 2 % for a tenth).
    func holding(_ pages: [String]) -> PieceSheet? {
        guard breaks == .encoded else { return nil }
        let closer = Double((gap - Self.leastLineGap) * Self.unit)
        let over = pages.compactMap { page -> (now: Double, closer: Double)? in
            guard let lowest = Self.lowestLine(of: page) else { return nil }
            let past = lowest + Double(2 * Self.foot - height)
            return (past, past - closer * Double(page.components(separatedBy: "class=\"system\"").count - 2))
        }
        guard over.contains(where: { $0.now > 0 }) else { return nil }
        var next = self
        next.gap = Self.leastLineGap
        next.height += Int(max(0, over.map { $0.closer }.max() ?? 0).rounded(.up))
        return next
    }

    /// How far below the top margin a page's lowest staff ends: the last staff Verovio draws on it.
    static func lowestLine(of page: String) -> Double? {
        guard let staff = page.range(of: "class=\"staff\"", options: .backwards) else { return nil }
        // Its five lines come first in it, horizontal, in tenths of the page's units.
        let lines = page[staff.upperBound...].prefix(600).components(separatedBy: "<path d=\"M").dropFirst().prefix(5)
        return lines.compactMap { line in line.split(separator: " ", maxSplits: 2).dropFirst().first.flatMap { Double($0) } }.max().map { $0 / 10 }
    }
}
