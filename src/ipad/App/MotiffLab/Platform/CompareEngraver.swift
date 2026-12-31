import Foundation

/// Two places compared engraved for their page by Verovio (RowsNotation in music-core writes them): one line without breaks, as the
/// draft's rows are, spread out where it would leave the page's width empty.
enum CompareEngraver {
    /// How large the page shows the notes at most, and how far apart they may be spread beside how they stand by themselves (`MOST` of compare-sheet.ts).
    static let most = 1.25
    private static let spread = 2.0

    /// The room of the notes on a page `width` wide (compare.css).
    static func room(in width: CGFloat) -> CGFloat {
        width - 2 * (width > PolkaBarMeasure.titleMiddleLeast ? PolkaCompareMeasure.side : PolkaCompareMeasure.sideNarrow)
    }

    /// How wide a line is engraved that is `natural` wide by itself, in the engraving's pixels; nil where it stays so.
    static func wide(natural: Double, room: CGFloat) -> Double? {
        let wide = min(Double(room) / most, natural * spread)
        return wide > natural ? wide : nil
    }

    /// The `document` as SVG; nil when it could not be laid out.
    static func engrave(_ document: String, width: CGFloat) async -> String? {
        let natural = DraftEngraver.options(plain: false, width: 0)
        guard let svg = await DraftEngraver.engrave([document], options: natural)?.first else { return nil }
        guard let size = Engraver.viewBox(svg), let wide = wide(natural: size.width, room: room(in: width)) else { return svg }
        // A unit more than the notes need: at their very width Verovio begins another line.
        let spread = natural.merging(["breaks": "auto", "adjustPageWidth": false, "pageWidth": Int(wide * DraftEngraver.units) + 1, "minLastJustification": 0]) { $1 }
        return await DraftEngraver.engrave([document], options: spread)?.first
    }
}
