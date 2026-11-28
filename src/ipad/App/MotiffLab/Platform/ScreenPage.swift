import UIKit

/// The page «Ноты крупнее» lays the notes out on (spec score-reading §4.3: pages of the screen's shape for the
/// orientation): the room between the strips when a window fills the screen in that orientation, less the page's margins
/// (score.css: `--s-4` at the sides, `--pad-top` and `--pad-bottom`, both `--s-4`, above and below), in whole points. It
/// comes from the screen and its scene, never from the window or the web view (E-score-15): the orientation is the
/// scene's, the strips are their fixed heights (`DockedStrip.heights`) and the safe area is the screen's, so Split View,
/// Stage Manager and the shelf lifted over a keyboard's bar show the same layout, smaller where the window is, and never
/// lay it out again.
enum ScreenPage {
    /// The screen's safe area for the height (the status bar and the home indicator) in each orientation, kept from a
    /// window as tall as the screen (full screen or Split View); one owner, `current`.
    @MainActor private static var safeAreas: [Bool: CGFloat] = [:]

    /// The page for the screen now, from the scene of `window`, else the app's active one, with whether it is landscape;
    /// nil with no scene.
    @MainActor
    static func current(in window: UIWindow? = nil) -> (landscape: Bool, page: CGSize)? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = window?.windowScene ?? scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first,
              let shown = window ?? scene.keyWindow ?? scene.windows.first
        else { return nil }
        let orientation = scene.effectiveGeometry.interfaceOrientation
        let landscape = orientation == .unknown ? shown.bounds.width > shown.bounds.height : orientation.isLandscape
        let screen = scene.screen.bounds.size
        let insets = shown.safeAreaInsets.top + shown.safeAreaInsets.bottom
        let safe = safeArea(window: shown.bounds.size, screen: screen, landscape: landscape, insets: insets, kept: safeAreas[landscape])
        if safe.keep { safeAreas[landscape] = safe.height }
        return size(screen: screen, landscape: landscape, safeArea: safe.height, strips: DockedStrip.heights).map { (landscape: landscape, page: $0) }
    }

    /// The screen's safe area for the height: a window as tall as the screen has it (`keep`), any other the one kept from
    /// such a window (a Stage Manager window has insets of its own), else its own.
    static func safeArea(window: CGSize, screen: CGSize, landscape: Bool, insets: CGFloat, kept: CGFloat?) -> (height: CGFloat, keep: Bool) {
        let tall = landscape ? min(screen.width, screen.height) : max(screen.width, screen.height)
        return window.height >= tall ? (insets, true) : (kept ?? insets, false)
    }

    /// The page for `screen`, its size either way round, in `landscape` or portrait, with `safeArea` points of its height
    /// clear and `strips` taken by the strips; nil when nothing is left.
    static func size(screen: CGSize, landscape: Bool, safeArea: CGFloat, strips: CGFloat, margin: CGFloat = CGFloat.ds("s-4")) -> CGSize? {
        let long = max(screen.width, screen.height)
        let short = min(screen.width, screen.height)
        let width = (landscape ? long : short) - 2 * margin
        let height = (landscape ? short : long) - safeArea - strips - 2 * margin
        guard width > 0, height > 0 else { return nil }
        return CGSize(width: width.rounded(), height: height.rounded())
    }
}
