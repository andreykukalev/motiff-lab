import Foundation

/// The colours bars are filled with (facade `highlight.add` colour; the names are the project file's), as the stylus' palette has
/// them in turn (canvas ST-07): pink, yellow, green, blue and lilac. Their hues are the kit's fills (InkPaint, score.css).
enum HighlightInk: String, CaseIterable, Equatable, Sendable {
    case pink, amber, forest, blue, violet
}
