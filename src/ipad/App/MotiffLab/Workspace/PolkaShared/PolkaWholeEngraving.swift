import CoreGraphics
import Foundation

/// The whole piece engraved small on one page (canvas B-07, P-06): music-core writes its notation as the screen shows it,
/// Verovio lays it out across the width, with room over each line for the names of the musician's phrases. The notes
/// are as large as lets every line show at once, within `least` and `most`; a longer piece has the size the canvas
/// draws (`usual`) and is scrolled.
struct PolkaWholeEngraving: Equatable, Sendable {
    let svg: String
    let timemap: String
    /// How high it is at the width it was laid out for, in points.
    let height: Double

    /// Verovio's scales, in per cent of its own size.
    static let usual = 18
    static let least = 14
    static let most = 34
    /// The most times one piece is laid out to find its size.
    static let layouts = 3
    /// The room over a line's notes for a phrase's name and bracket, and under the last line's, in points.
    static let over = 34.0
    static let under = 10.0
    /// The room before a line for what Verovio writes before the staves, the piano's brace and half of the first bar's
    /// number, to three figures; in the page's units, as `pageWidth`, so it goes with the scale.
    static let before = 32
    /// A line more or less changes how many bars a line holds too, so the height goes slower than the scale's square.
    static let growth = 0.6

    static func options(width: Double, scale: Int) -> String {
        let unit = 100 / Double(scale)
        // `spacingSystem` is in Verovio's own units, nine to the page's one, at most 48.
        return """
        {"font": "Leland", "scale": \(scale), "pageWidth": \(Int((width * unit).rounded())), "pageHeight": 60000, "adjustPageHeight": true,
         "pageMarginLeft": \(before), "pageMarginRight": 0, "pageMarginTop": \(Int((over * unit).rounded())), "pageMarginBottom": \(Int((under * unit).rounded())),
         "spacingSystem": \(min(48, Int((over * unit / 9).rounded()))), "breaks": "auto", "header": "none", "footer": "none", "svgViewBox": true,
         "expandNever": true}
        """
    }

    /// The piece `lay` lays out at a scale, as large as fits `room`; at `usual` where none that is tried does.
    static func fitting(_ room: Double, lay: (_ scale: Int) -> PolkaWholeEngraving?) -> PolkaWholeEngraving? {
        guard room > 0, let first = lay(usual) else { return nil }
        var laid = [usual: first]
        var last = (scale: usual, height: first.height)
        while laid.count < layouts, last.height > 0 {
            let next = min(Int(Double(last.scale) * pow(room / last.height, growth)), most)
            guard next >= least, laid[next] == nil, let other = lay(next) else { break }
            laid[next] = other
            last = (next, other.height)
        }
        return laid.filter { $0.value.height <= room }.max { $0.key < $1.key }?.value ?? first
    }

    /// An open piece engraved for `room`, moved by `semitones`; nil when music-core or Verovio cannot, and for one too
    /// long for one page. Call it through `MusicCore.run`.
    static func engrave(piece: Int32, semitones: Int, room: CGSize) -> PolkaWholeEngraving? {
        let request = facadeRequest(semitones == 0 ? [:] : ["semitones": semitones])
        guard let mei = facadeObject(PieceCore(piece: piece).send(.notation, request))?["mei"] as? String, !mei.isEmpty else { return nil }
        let engraver = Engraver()
        return fitting(room.height) { scale in
            engraver.setOptions(options(width: room.width, scale: scale))
            guard engraver.load(mei), engraver.pageCount == 1 else { return nil }
            let svg = engraver.svg(page: 1)
            return ReferenceEngraving.viewBox(svg).map { box in
                PolkaWholeEngraving(svg: svg, timemap: engraver.timemap(), height: box.height * room.width / box.width)
            }
        }
    }
}
