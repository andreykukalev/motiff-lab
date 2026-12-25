import Foundation

/// A piece's notes laid out on its own lines: the piece keeps the lines and pages (`LinesAnswer`), so they stay whatever
/// later version of the app or of Verovio lays them out, and turning the iPad, a panel or a zoom never moves a bar.
struct PieceLayout {
    private let core: PieceCore
    private let title: String
    private let language: String

    private init(piece: Int32, title: String, language: String) {
        core = PieceCore(piece: piece)
        self.title = title
        self.language = language
    }

    /// The pages of an open piece on its lines, those of a piece with none yet written into it first (`lines.set`, which
    /// its file keeps with the next save), as `former` tells where the piece says nothing itself; with `semitones` the notes are
    /// moved that far, on the same lines. Call it through `MusicCore.run`.
    static func engrave(piece: Int32, title: String, former: FormerView, semitones: Int, language: String) -> Result<Engraving, EngraveError> {
        PieceLayout(piece: piece, title: title, language: language).engraved(former: former, semitones: semitones)
    }

    /// The numbers of bars in a line that are offered, and whether the notes of the written key keep apart on such lines;
    /// none when the piece cannot be measured. Call it through `MusicCore.run`.
    static func numbers(piece: Int32, title: String, language: String) -> [Number] {
        PieceLayout(piece: piece, title: title, language: language).numbers()
    }

    /// A number of bars in a line of the list, and whether it can be chosen: not where the notes would run together.
    struct Number: Equatable, Sendable {
        let bars: Int
        let fits: Bool
    }

    private func engraved(former: FormerView, semitones: Int) -> Result<Engraving, EngraveError> {
        guard var lines = core.linesHere() else {
            return notation(moved: semitones).flatMap { Engraver.layOut($0, options: Engraver.a4(evenness: 1), language: language) }
        }
        let spacing = lines.spacing ?? former.spacing
        if !lines.settled {
            // «Размер нот» of before 1.28: the number of bars in a line nearest to those it gave. A piece read then from its
            // PDF stays on those very lines instead («Как сейчас»).
            let page = PieceSheet(former: lines, stretch: former.stretch, spacing: spacing)
            if !lines.now, let page, let counted = countedLines(former: page, spacing: spacing) { lines = counted }
            // The lines are the written notes', whichever key is shown first; «Обычно» are those of even bars, whichever are
            // shown: «Плотные» changes how wide a bar is, never its line.
            let first = lines.choice == .usual ? .even : spacing
            let now = lines.choice == .now ? page : nil
            let laid = notation(moved: 0).flatMap { written in
                pages(of: written, on: now ?? sheet(for: lines, spacing: first, shown: written, moved: 0)).map { (Self.starts(in: $0.pages, from: written.firstBar), $0) }
            }
            guard case .success(let (told, engraving)) = laid else { return laid.map { $0.1 } }
            var fields: [String: Any] = ["starts": lines.starts.isEmpty ? told.lines : lines.starts, "pages": told.pages, "spacing": spacing.rawValue]
            // From then on the size is of a page across the width, on every iPad.
            let stretched = now != nil && former.stretch > 1
            if stretched, let percent = lines.former { fields["former"] = Int((Double(percent) / former.stretch).rounded()) }
            let kept = core.setLinesHere(fields)
            if semitones == 0, first == spacing, !stretched || kept == nil { return .success(engraving) }
            // Notes only shown over the piece keep nothing: Verovio parts them, as wide as they are asked for.
            if let kept { lines = kept }
        }
        return notation(moved: semitones).flatMap { pages(of: $0, on: sheet(for: lines, spacing: spacing, shown: $0, moved: semitones)) }
    }

    /// The lines of the offered number of bars nearest to those the notes stood on, on their `former` page, written into the
    /// piece; nil when none fits or the piece keeps nothing.
    private func countedLines(former sheet: PieceSheet, spacing: LinesAnswer.Spacing) -> LinesAnswer? {
        guard case .success(let written) = notation(moved: 0),
              case .success(let former) = Engraver.layOut(written, options: sheet.options, language: language) else { return nil }
        let lines = former.pages.reduce(0) { $0 + $1.components(separatedBy: "class=\"system\"").count - 1 }
        let bars = former.pages.reduce(0) { $0 + $1.components(separatedBy: "class=\"measure\"").count - 1 }
        guard let nearest = Self.nearest(to: Double(bars) / Double(max(lines, 1)), of: numbers()) else { return nil }
        return core.setLinesHere(["choice": "bars", "barsInLine": nearest, "spacing": spacing.rawValue])
    }

    /// The number that can be chosen nearest to `mean` bars in a line, of two as near the smaller, whose notes are larger.
    static func nearest(to mean: Double, of numbers: [Number]) -> Int? {
        numbers.filter(\.fits).map(\.bars).min { (abs(Double($0) - mean), $0) < (abs(Double($1) - mean), $1) }
    }

    private func numbers() -> [Number] {
        guard let offered = core.linesNumbersHere(), case .success(let written) = notation(moved: 0), let dense = BarWidths.of(written, evenness: 0) else { return [] }
        return offered.numbers.map { number in
            Number(bars: number.barsInLine, fits: PieceSheet.holds(least: dense.lines(from: number.starts.map { $0 - written.firstBar }).least))
        }
    }

    /// The sheet for `lines`, its bars as even as the notes `shown`, `semitones` from the written ones, keep apart on it. A number of bars in a line has the
    /// sheet of the written notes in every key, so another key never changes the size.
    private func sheet(for lines: LinesAnswer, spacing: LinesAnswer.Spacing, shown: Engraver.Notation, moved semitones: Int) -> PieceSheet {
        func measured(_ notation: Engraver.Notation) -> LineWidths? {
            let starts = lines.starts.map { $0 - notation.firstBar }
            guard let dense = BarWidths.of(notation, evenness: 0), let even = BarWidths.of(notation, evenness: 1) else { return nil }
            return LineWidths(dense: dense.lines(from: starts), even: even.lines(from: starts))
        }
        let written = lines.choice != .bars ? nil : semitones == 0 ? shown : try? notation(moved: 0).get()
        var sheet = PieceSheet(lines, measured: written.flatMap(measured))
        guard spacing == .even else {
            sheet.evenness = 0
            return sheet
        }
        // «Обычно» are lines of even bars: they were parted so that nothing touches.
        guard lines.choice != .usual, !lines.starts.isEmpty, let widths = measured(shown) else { return sheet }
        sheet.evenness = sheet.evenness(of: widths)
        return sheet
    }

    private func notation(moved semitones: Int) -> Result<Engraver.Notation, EngraveError> {
        Engraver.notation(piece: core.piece, title: title, semitones: semitones, language: language)
    }

    /// The notation laid out on `sheet`, and again on one its pages fit where they run over its foot: twice at most, as
    /// lines that cannot come as close as counted leave a little more to grow by.
    private func pages(of notation: Engraver.Notation, on sheet: PieceSheet, again: Int = 2) -> Result<Engraving, EngraveError> {
        let laid = Engraver.layOut(notation, options: sheet.options, language: language)
        guard again > 0, case .success(let engraving) = laid, let higher = sheet.holding(engraving.pages) else { return laid }
        return pages(of: notation, on: higher, again: again - 1)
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
