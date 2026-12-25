import UIKit

/// How this iPad showed the notes before 1.28, for the pieces of then, which open as they were and keep it as their own: how
/// even the bars were, a setting of the device (`score.evenBars`), and how wide the page of «Размер нот» stood for its height.
/// Kept apart once, as music-core's settings no longer have the one and the other can be chosen anew.
struct FormerView: Equatable, Sendable {
    var spacing = LinesAnswer.Spacing.even
    /// How much more of the notes a line held than on a page across the screen's width: with a page whole («Целиком») 1.27 laid
    /// the larger notes out on the screen's shape, wider than an A4 page as high.
    var stretch = 1.0

    static let spacingKey = "motiff.formerSpacing"
    static let wholeKey = "motiff.formerWholePage"
    static let setting = "score.evenBars"

    /// Keeps what was chosen; once, as the app starts and before its settings are read.
    static func keep(in defaults: UserDefaults = .standard) {
        if defaults.object(forKey: wholeKey) == nil {
            let view = PageViewSettings.saved(in: defaults)
            defaults.set(view.turning == .pages && view.portraitSize == .page, forKey: wholeKey)
        }
        guard defaults.string(forKey: spacingKey) == nil,
              let kept = (defaults.dictionary(forKey: DeviceSettings.storeKey) as? [String: String])?[setting] else { return }
        defaults.set((kept == "off" ? LinesAnswer.Spacing.dense : .even).rawValue, forKey: spacingKey)
    }

    /// What was kept, the page's shape by the screen of the app's window; upright, however the iPad is held.
    @MainActor
    static func saved(in defaults: UserDefaults = .standard) -> FormerView {
        let spacing = defaults.string(forKey: spacingKey).flatMap(LinesAnswer.Spacing.init) ?? .even
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first
        guard defaults.bool(forKey: wholeKey), let window, let screen = window.windowScene?.screen.bounds.size else { return FormerView(spacing: spacing) }
        return FormerView(spacing: spacing, stretch: stretch(screen: screen, safeArea: window.safeAreaInsets.top + window.safeAreaInsets.bottom))
    }

    /// The page's stretch on a screen, `safeArea` of its height clear.
    static func stretch(screen: CGSize, safeArea: CGFloat) -> Double {
        let width = min(screen.width, screen.height) - Room.sides
        let height = max(screen.width, screen.height) - safeArea - Room.strips - Room.sides
        guard width > 0, height > 0 else { return 1 }
        return max(1, width / (height * 210 / 297))
    }

    /// What 1.27 left of the screen upright: its top row, its thin strip and its shelf of two rows, and the page's margins on
    /// both sides. History, not the kit's sizes of today.
    private enum Room {
        static let strips: CGFloat = 236
        static let sides: CGFloat = 32
    }
}
