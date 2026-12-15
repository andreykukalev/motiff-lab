import SwiftUI
import UIKit

// The old interface's measures and colours for what Platform's kept types lay out or name (v2.0 stage 0,
// docs/v20-kept-layer.md): the page «Ноты крупнее» lays the notes out on, the page-turn's taps at the edges, and the
// highlight inks' colours. It goes with the kit's tokens at the cutover, and no kept type reads it.

extension ScreenPage.Room {
    /// The old interface's: both strips at the default text size (`DockedStrip.heights`), the page's margins and the
    /// status bar's height. MotiffLabApp hands it to `ScreenPage.room` as the app starts.
    @MainActor
    static var docked: ScreenPage.Room {
        ScreenPage.Room(strips: DockedStrip.heights, margin: pageMargin, statusBar: statusBarHeight)
    }

    /// The page's margins (score.css: `--s-4` at the sides, `--pad-top` and `--pad-bottom`, both `--s-4`, above and below).
    static var pageMargin: CGFloat { CGFloat.ds("s-4") }
    /// The status bar's height, as the library's header has it (`s-6`).
    static var statusBarHeight: CGFloat { CGFloat.ds("s-6") }
}

extension ScreenPage {
    /// `unkept` with the old interface's status bar.
    static func unkept(other: CGFloat?, insets: CGFloat, statusBarHidden: Bool) -> CGFloat {
        unkept(other: other, insets: insets, statusBarHidden: statusBarHidden, statusBar: Room.statusBarHeight)
    }

    /// `size` with the old interface's margins.
    static func size(screen: CGSize, landscape: Bool, safeArea: CGFloat, strips: CGFloat) -> CGSize? {
        size(screen: screen, landscape: landscape, safeArea: safeArea, strips: strips, margin: Room.pageMargin)
    }
}

extension PageTurnGestures {
    /// Over `view`: the two fingers' double tap; with `swipes`, the swipes; with `edgeTaps`, the taps within a fingertip
    /// (`--h-touch`) of its edges, as on the notes (`edgeTurn`, Scripts/score/page-turn.ts).
    func attach(to view: UIView, swipes: Bool = true, edgeTaps: Bool = false) {
        attach(to: view, swipes: swipes, edgeZone: edgeTaps ? CGFloat.ds("h-touch") : nil)
    }

    /// `edgeTurn` within a fingertip (`--h-touch`) of the edges.
    static func edgeTurn(_ x: CGFloat, width: CGFloat) -> Int {
        edgeTurn(x, width: width, zone: CGFloat.ds("h-touch"))
    }
}

extension HighlightInk {
    /// The kit's colour of an ink by its name: the amber highlighter's, or the ink's token ("ink-graphite" too).
    static func color(_ name: String) -> Color {
        name == "amber" ? .ds("amber") : .ds("ink-\(name)")
    }

    var color: Color { Self.color(rawValue) }
}
