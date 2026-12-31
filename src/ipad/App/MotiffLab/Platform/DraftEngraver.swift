import Foundation

/// The draft's rows engraved for its sheet by Verovio (RowsNotation in music-core writes them): one strip without line breaks for
/// the rows lined up bar under bar, and another for each at a pace of its own; as ordinary notes, whose lines fill the sheet's
/// `width`, while there is nothing to compare. The page's CSS sets the size, so all go by one scale.
enum DraftEngraver {
    /// How many of Verovio's units a point of the screen is on the page (`scale` 50: draft-strip.ts).
    static let units = 2.0
    /// The page's room beside the notes on either side (`draft-notes` of its CSS).
    static let side = 2 * PolkaSpace.lg

    static func options(plain: Bool, width: CGFloat) -> [String: Any] {
        let page: [String: Any] = ["font": "Leland", "scale": 50, "pageHeight": 60000, "adjustPageHeight": true, "pageMarginLeft": 0, "pageMarginRight": 0,
                                   "pageMarginTop": 40, "pageMarginBottom": 20, "header": "none", "footer": "none", "mnumInterval": 0, "svgViewBox": true]
        let lines: [String: Any] = plain
            ? ["breaks": "auto", "adjustPageWidth": false, "pageWidth": Int(max(width - 2 * side, 1) * units), "minLastJustification": 0.8]
            : ["breaks": "none", "adjustPageWidth": true]
        return page.merging(lines) { $1 }
    }

    /// The documents as SVG; nil when one could not be laid out.
    static func engrave(_ documents: [String], plain: Bool, width: CGFloat) async -> [String]? {
        await engrave(documents, options: options(plain: plain, width: width))
    }

    /// The same with Verovio's `options` given.
    static func engrave(_ documents: [String], options: [String: Any]) async -> [String]? {
        guard let data = try? JSONSerialization.data(withJSONObject: options) else { return nil }
        let options = String(decoding: data, as: UTF8.self)
        return await MusicCore.run {
            let drawn = documents.compactMap { Engraver.strip(of: $0, options: options) }
            return drawn.count == documents.count ? drawn : nil
        }
    }
}
