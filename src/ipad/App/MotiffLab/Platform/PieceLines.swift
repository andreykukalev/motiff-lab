import Foundation

/// The lines a piece's notes stand on (`lines`, `lines.set`, decision record 0047): which the musician reads them on, and
/// the first bar of each line and page, which the piece's file keeps from the first time they are laid out.
struct LinesAnswer: Decodable, Equatable, Sendable {
    enum Choice: String, Decodable, Sendable {
        /// «Обычно»: those the app chose, once.
        case usual
        /// «Как в PDF»: the paper's, or those a MusicXML file marks.
        case source
        /// «Как сейчас»: for notes read before the app kept their lines, those they showed when it began to.
        case now
        /// A number of bars in every line.
        case bars
    }

    enum Spacing: String, Decodable, Sendable {
        case even, dense
    }

    /// The printed notes' size, in millimetres: how high a staff is and how long a line.
    struct Size: Decodable, Equatable, Sendable {
        let staff: Double
        let line: Double
    }

    let choice: Choice
    /// How wide the bars are, nil while it was not chosen for the piece.
    let spacing: Spacing?
    /// The first bar of each line and of each page; empty until they are known.
    let starts: [Int]
    let pages: [Int]
    /// Whether the piece keeps both.
    let settled: Bool
    let size: Size?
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
    let evenBars: Bool

    init(_ lines: LinesAnswer, evenBars: Bool) {
        self.evenBars = evenBars
        breaks = lines.settled ? .encoded : lines.starts.isEmpty ? .auto : .line
        if lines.choice == .source, let size = lines.size {
            let unit = Self.staff / size.staff
            let paper = min(max(Self.paperWidth, size.line + Self.paperSides.lowerBound), size.line + Self.paperSides.upperBound)
            width = Int((paper * unit).rounded())
            sides = Int(((paper - size.line) / 2 * unit).rounded())
        } else {
            width = lines.choice == .now ? Self.formerWidth : Self.usualWidth
        }
        height = Self.height(of: width)
    }

    /// How high a sheet `width` wide is, in A4's shape.
    private static func height(of width: Int) -> Int { Int((Double(width) * 297 / 210).rounded()) }

    /// Verovio's options for it.
    var options: String {
        Engraver.a4(evenBars: evenBars, changed: [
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

/// A piece's notes laid out on its own lines: the piece keeps the lines and pages (`LinesAnswer`), so they stay whatever
/// later version of the app or of Verovio lays them out, and turning the iPad, a panel or a zoom never moves a bar.
enum PieceLayout {
    /// The pages of an open piece on its lines, those of a piece with none yet written into it first (`lines.set`, which
    /// its file keeps with the next save). `evenBars` is the bars' width where the piece has none chosen; with
    /// `semitones` the notes are moved that far, on the same lines. Call it through `MusicCore.run`.
    static func engrave(piece: Int32, title: String, evenBars: Bool, semitones: Int, language: String) -> Result<Engraving, EngraveError> {
        let core = PieceCore(piece: piece)
        guard var lines = core.linesHere() else {
            return Engraver.engrave(piece: piece, title: title, options: Engraver.a4(evenBars: evenBars), semitones: semitones, language: language)
        }
        func notation(moved semitones: Int) -> Result<Engraver.Notation, EngraveError> {
            Engraver.notation(piece: piece, title: title, semitones: semitones, language: language)
        }
        let even = lines.spacing.map { $0 == .even } ?? evenBars
        if !lines.settled {
            // The lines are the written notes', whichever key is shown first; «Обычно» are those of even bars, whichever are
            // shown: «Плотные» changes how wide a bar is, never its line.
            let evenFirst = even || lines.choice == .usual
            let laid = notation(moved: 0).flatMap { written in
                pages(of: written, on: PieceSheet(lines, evenBars: evenFirst), language: language).map { (starts(in: $0.pages, from: written.firstBar), $0) }
            }
            guard case .success(let (told, engraving)) = laid else { return laid.map { $0.1 } }
            let kept = core.setLinesHere(starts: lines.starts.isEmpty ? told.lines : lines.starts, pages: told.pages)
            if semitones == 0, evenFirst == even { return .success(engraving) }
            // Notes only shown over the piece keep nothing: Verovio parts them, as wide as they are asked for.
            if let kept { lines = kept }
        }
        return notation(moved: semitones).flatMap { pages(of: $0, on: PieceSheet(lines, evenBars: even), language: language) }
    }

    /// The notation laid out on `sheet`, and again on one its pages fit where they run over its foot: twice at most, as
    /// lines that cannot come as close as counted leave a little more to grow by.
    private static func pages(of notation: Engraver.Notation, on sheet: PieceSheet, again: Int = 2, language: String) -> Result<Engraving, EngraveError> {
        let laid = Engraver.layOut(notation, options: sheet.options, language: language)
        guard again > 0, case .success(let engraving) = laid, let higher = sheet.holding(engraving.pages) else { return laid }
        return pages(of: notation, on: higher, again: again - 1, language: language)
    }

    /// The first bar of each line and of each page of pages engraved from bar `first` on: Verovio draws the bars in order.
    static func starts(in pages: [String], from first: Int) -> (lines: [Int], pages: [Int]) {
        var bar = first
        var lines: [Int] = [], begun: [Int] = []
        for page in pages {
            begun.append(bar)
            for line in page.components(separatedBy: "class=\"system\"").dropFirst() {
                lines.append(bar)
                bar += line.components(separatedBy: "class=\"measure\"").count - 1
            }
        }
        return (lines, begun)
    }
}
