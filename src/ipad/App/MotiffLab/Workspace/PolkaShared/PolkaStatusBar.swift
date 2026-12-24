import SwiftUI

extension View {
    /// The system's bar, the time and the battery, is dark while it lies on the white page (`lies`) in the dark theme,
    /// which draws it light. SwiftUI ties the bar to the theme of the whole window, and the app's theme does not change
    /// here: only the bar's style does.
    func polkaStatusBarOnPage(_ lies: Bool) -> some View { modifier(PolkaStatusBarOnPage(lies: lies)) }
}

private struct PolkaStatusBarOnPage: ViewModifier {
    let lies: Bool
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View { content.background { PolkaStatusBarDark(on: lies && scheme == .dark) } }
}

private struct PolkaStatusBarDark: UIViewRepresentable {
    let on: Bool

    func makeUIView(context: Context) -> PolkaStatusBarAnchor { PolkaStatusBarAnchor() }

    func updateUIView(_ view: PolkaStatusBarAnchor, context: Context) { view.dark = on }
}

/// Holds the bar dark while it is in a window and is told to (`dark`): the style of the bar is the uppermost window's to
/// say, so a clear one stands over the app's meanwhile. It takes no touch and has nothing for VoiceOver.
private final class PolkaStatusBarAnchor: UIView {
    var dark = false { didSet { if dark != oldValue { showOrHideWindow() } } }
    private var over: PolkaStatusBarWindow?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        showOrHideWindow()
    }

    private func showOrHideWindow() {
        let scene = dark ? window?.windowScene : nil
        guard over?.windowScene !== scene else { return }
        over?.isHidden = true
        over = scene.map(PolkaStatusBarWindow.init(over:))
        over?.isHidden = false
    }
}

final class PolkaStatusBarWindow: UIWindow {
    init(over scene: UIWindowScene) {
        super.init(windowScene: scene)
        windowLevel = .normal + 1
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        rootViewController = PolkaStatusBarController()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }
}

private final class PolkaStatusBarController: UIViewController {
    override var preferredStatusBarStyle: UIStatusBarStyle { .darkContent }
}
