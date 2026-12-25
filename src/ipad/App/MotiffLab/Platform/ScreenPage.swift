import UIKit

/// The page «Ноты крупнее» lays the notes out on (spec score-reading §4.3: pages of the screen's shape for the
/// orientation): the room between the strips when a window fills the screen in that orientation, less the page's margins
/// above, below and at the sides, in whole points. It comes from the screen and its scene, never from the window or the web
/// view (E-score-15): the orientation is the scene's, the strips are their heights at the default text size (at a larger
/// Dynamic Type they grow and the page shows a little smaller) and the safe area is the screen's, so Split View, Stage
/// Manager and the shelf lifted over a keyboard's bar show the same layout, smaller where the window is, and never lay it
/// out again. The strips and the margins are the interface's (`room`).
enum ScreenPage {
    /// What the interface takes of the screen around the page: its strips' heights together, the page's margin on each
    /// side, and the status bar's height where it is hidden (the piece screen's: `PolkaPieceScreen.pageRoom`).
    struct Room: Sendable {
        /// By the screen's width: the shelf has two rows on a narrow one.
        var strips: @Sendable (CGFloat) -> CGFloat
        var margin: CGFloat
        var statusBar: CGFloat
    }

    /// The interface's room, which it hands over as the app starts; no page is known before.
    @MainActor static var room: Room?

    /// A screen in one orientation: an external display keeps a safe area of its own.
    private struct Kept: Hashable {
        let screen: ObjectIdentifier
        let landscape: Bool
    }

    /// The screen's safe area for the height (the status bar and the home indicator), the first measure from a window as
    /// tall as the screen (full screen or Split View) for each screen and orientation, kept for good, so a status bar
    /// hidden later (concert mode, e-7) never lays the notes out again (decision 29). Written only by `keepSafeArea`.
    @MainActor private static var safeAreas: [Kept: CGFloat] = [:]

    /// Keeps the screen's safe area from `window`, else the app's active scene's, when none is kept for its screen and
    /// orientation yet, the window is as tall as the screen and the status bar shows (not concert mode's,
    /// E-concert-5); changes what `page` answers from then on.
    @MainActor
    static func keepSafeArea(from window: UIWindow? = nil) {
        guard let shown = shown(in: window) else { return }
        let key = Kept(screen: ObjectIdentifier(shown.scene.screen), landscape: shown.landscape)
        safeAreas[key] = kept(
            safeAreas[key], window: shown.window.bounds.size, screen: shown.scene.screen.bounds.size, landscape: shown.landscape,
            insets: insets(of: shown.window), statusBarHidden: shown.scene.statusBarManager?.isStatusBarHidden ?? false
        )
    }

    /// The page for the screen now, from the scene of `window`, else the app's active one: the safe area kept for the
    /// screen, else the window's own (a launch straight into a Stage Manager window or Slide Over, until a window as tall
    /// as the screen is seen; `unkept`); nil with no scene or before the interface gave its `room`. Reads only.
    @MainActor
    static func page(in window: UIWindow? = nil) -> CGSize? {
        guard let room = Self.room, let shown = shown(in: window) else { return nil }
        let screen = ObjectIdentifier(shown.scene.screen)
        let key = Kept(screen: screen, landscape: shown.landscape)
        let safeArea = safeAreas[key] ?? unkept(
            other: safeAreas[Kept(screen: screen, landscape: !shown.landscape)], insets: insets(of: shown.window),
            statusBarHidden: shown.scene.statusBarManager?.isStatusBarHidden ?? false, statusBar: room.statusBar
        )
        let bounds = shown.scene.screen.bounds.size
        let wide = shown.landscape ? max(bounds.width, bounds.height) : min(bounds.width, bounds.height)
        return size(screen: bounds, landscape: shown.landscape, safeArea: safeArea, strips: room.strips(wide), margin: room.margin)
    }

    /// The scene `window` is in, else the app's active one, a window of it and whether it is landscape.
    @MainActor
    private static func shown(in window: UIWindow?) -> (scene: UIWindowScene, window: UIWindow, landscape: Bool)? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = window?.windowScene ?? scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first,
              let shown = window ?? scene.keyWindow ?? scene.windows.first
        else { return nil }
        return (scene, shown, isLandscape(scene.effectiveGeometry.interfaceOrientation, window: shown.bounds.size))
    }

    @MainActor
    private static func insets(of window: UIWindow) -> CGFloat {
        window.safeAreaInsets.top + window.safeAreaInsets.bottom
    }

    /// Whether the page is the landscape one: by the scene's orientation, by the window's shape only when the scene does
    /// not know it.
    static func isLandscape(_ orientation: UIInterfaceOrientation, window: CGSize) -> Bool {
        orientation == .unknown ? window.width > window.height : orientation.isLandscape
    }

    /// The safe area to keep: the one kept already, else `insets` from a window as tall as the screen with the status bar
    /// shown, else none yet.
    static func kept(_ kept: CGFloat?, window: CGSize, screen: CGSize, landscape: Bool, insets: CGFloat, statusBarHidden: Bool = false) -> CGFloat? {
        let tall = landscape ? min(screen.width, screen.height) : max(screen.width, screen.height)
        return kept ?? (window.height >= tall && !statusBarHidden ? insets : nil)
    }

    /// The safe area for the height where none is kept for the orientation: the window's `insets`; while the status bar is
    /// hidden (concert mode, the iPad turned to an orientation not seen yet), the one kept for the `other` orientation, an
    /// iPad's being the same both ways, else the insets with the status bar's height (`statusBar`), so the notes are laid
    /// out on «Пюпитр»'s page and not again as it comes back (E-concert-5).
    static func unkept(other: CGFloat?, insets: CGFloat, statusBarHidden: Bool, statusBar: CGFloat) -> CGFloat {
        guard statusBarHidden else { return insets }
        return other ?? insets + statusBar
    }

    /// The page for `screen`, its size either way round, in `landscape` or portrait, with `safeArea` points of its height
    /// clear, `strips` taken by the strips and `margin` on each side; nil when nothing is left.
    static func size(screen: CGSize, landscape: Bool, safeArea: CGFloat, strips: CGFloat, margin: CGFloat) -> CGSize? {
        let long = max(screen.width, screen.height)
        let short = min(screen.width, screen.height)
        let width = (landscape ? long : short) - 2 * margin
        let height = (landscape ? short : long) - safeArea - strips - 2 * margin
        guard width > 0, height > 0 else { return nil }
        return CGSize(width: width.rounded(), height: height.rounded())
    }
}
