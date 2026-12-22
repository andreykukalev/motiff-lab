import Foundation

/// The Reference's music engraved (v0.5, «Справочник»): music-core's MEI for a chord, a scale or a progression, laid out by
/// Verovio with the web's options (Scripts/reference/reference-score.ts, `referenceLayout`): a chord or a scale large and as
/// narrow as the music, a progression smaller and stretched across the width. `ReferenceNotation` shows it.
struct ReferenceEngraving: Equatable, Sendable {
    var svg: String
    /// The music's size in Verovio's pixels, from the SVG's view box.
    var width: Double
    var height: Double

    /// The web's scales: a chord or a scale 64, a progression of up to eight bars 48; `scale` for other music laid out
    /// so (bars of a piece on their own, PolkaNotesExcerpt).
    static func options(width: Double, stretch: Bool, scale given: Int? = nil) -> String {
        let scale = given ?? (stretch ? 48 : 64)
        let pageWidth = max(900, Int((width * 100 / Double(scale)).rounded()))
        return """
        {"font": "Leland", "scale": \(scale), "pageWidth": \(pageWidth), "pageHeight": 60000, "adjustPageHeight": true,
         "adjustPageWidth": \(stretch ? "false" : "true"), "pageMarginLeft": 20, "pageMarginRight": 20, "pageMarginTop": 40,
         "pageMarginBottom": 20, "breaks": "auto", "minLastJustification": \(stretch ? "0" : "0.8"), "header": "none",
         "footer": "none", "svgViewBox": true}
        """
    }

    /// Lays the MEI out at a width in points; nil when Verovio cannot. Call it through `MusicCore.run`.
    static func engrave(_ mei: String, width: Double, stretch: Bool) -> ReferenceEngraving? {
        guard !mei.isEmpty, width > 0 else { return nil }
        let engraver = Engraver()
        engraver.setOptions(options(width: width, stretch: stretch))
        guard engraver.load(mei), engraver.pageCount > 0 else { return nil }
        let svg = engraver.svg(page: 1)
        guard let size = viewBox(svg) else { return nil }
        return ReferenceEngraving(svg: svg, width: size.width, height: size.height)
    }

    /// The width and height of the first view box in an SVG: Verovio gives the music's size only so.
    static func viewBox(_ svg: String) -> (width: Double, height: Double)? {
        guard let start = svg.range(of: "viewBox=\"") else { return nil }
        let rest = svg[start.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        let numbers = rest[..<end].split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { Double($0) }
        guard numbers.count == 4, numbers[2] > 0, numbers[3] > 0 else { return nil }
        return (numbers[2], numbers[3])
    }

    /// The height the music takes at a width: a progression stretched to it, a chord or scale at most its own size.
    func height(at available: Double, stretch: Bool) -> Double {
        let shown = stretch ? available : min(available, width)
        return shown * height / width
    }
}
