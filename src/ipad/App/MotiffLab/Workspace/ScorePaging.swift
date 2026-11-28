import SwiftUI
import UIKit
import WebKit

/// ScoreController's part of «Вид страницы» (ADR 0036 section 3, spec score-reading §4, v1.7 e-3): the page is told the
/// view for the screen's shape (`showPageView`), and in «По страницам» it is turned from Swift by a swipe of what scrolls,
/// a key or a pedal and VoiceOver (`turn`); the page turns itself at a tap at the screen's edge
/// (ipad-page/page-turning.ts) and keeps which view it shows. A pinch still zooms; two fingers tapped twice or «Вернуть
/// размер» bring the chosen size back (`restoreSize`); while the music plays a pinch does not change the layout.
extension ScoreController {
    /// Whether the pages turn one view at a time, as the page was last told.
    var turnsPages: Bool { pageViewWanted?.turning == .pages }

    /// Whether a pinch has zoomed the page in from the chosen size.
    var zoomed: Bool {
        let scroll = webView.scrollView
        return scroll.zoomScale > scroll.minimumZoomScale * 1.01
    }

    /// Tells the page the view for the screen's shape, now and after every render; in «По страницам» the page does not
    /// bounce under a finger, as it stands still.
    func showPageView(_ view: PageViewSettings.Shown) {
        pageViewWanted = view
        webView.scrollView.bounces = view.turning != .pages
        guard shown else { return }
        Task { await sendPageViewNow() }
    }

    func sendPageViewNow() async {
        guard let pageViewWanted else { return }
        await scorePage.send(.pageView, pageViewWanted.page)
    }

    /// Turns `by` views forward (1) or back (-1) in «По страницам», at the chosen size: zoomed in, the size comes back
    /// first. Nothing in «Лентой» or in Expand, which stays on its passage.
    func turn(_ by: Int) {
        guard shown, turnsPages, !focusModel.focused else { return }
        if zoomed { restoreZoom() }
        Task { await scorePage.send(.turn, ["by": by]) }
    }

    /// Back to the chosen size after a pinch (the two fingers' double tap, «Вернуть размер»), on the view nearest.
    func restoreSize() {
        guard shown else { return }
        restoreZoom()
        if turnsPages { Task { await scorePage.send(.turn, ["by": 0]) } }
    }

    private func restoreZoom() {
        let scroll = webView.scrollView
        zoomedFrom = nil
        scroll.setZoomScale(scroll.minimumZoomScale, animated: false)
    }

    /// While the music plays in «По страницам» a pinch does not change the layout (spec §4.2); called with each position.
    func holdZoomWhilePlaying(_ playing: Bool) {
        let free = !(playing && turnsPages)
        if let pinch = webView.scrollView.pinchGestureRecognizer, pinch.isEnabled != free { pinch.isEnabled = free }
    }
}

/// The gestures over the score's web view that turn the pages (`ScoreController.turn`): a swipe left or right by what
/// scrolls the page (InputRules: the same pointers and fingers as the scroll view's pan, so a stroke of the pen never
/// turns), only in «По страницам», at the chosen size and outside Expand; and two fingers tapped twice, which bring the
/// chosen size back. Each recognises beside every other gesture.
@MainActor
final class PageTurnGestures: NSObject, UIGestureRecognizerDelegate {
    private let forward = UISwipeGestureRecognizer()
    private let back = UISwipeGestureRecognizer()
    private let restore = UITapGestureRecognizer()
    /// Whether a swipe turns now, and whether two fingers tapped twice bring the size back.
    var swipes: () -> Bool = { false }
    var restores: () -> Bool = { false }
    var turned: (Int) -> Void = { _ in }
    var restored: () -> Void = {}

    func attach(to view: UIView) {
        forward.direction = .left
        back.direction = .right
        restore.numberOfTouchesRequired = 2
        restore.numberOfTapsRequired = 2
        restore.cancelsTouchesInView = false
        forward.addTarget(self, action: #selector(swiped(_:)))
        back.addTarget(self, action: #selector(swiped(_:)))
        restore.addTarget(self, action: #selector(tapped))
        for recognizer in [forward, back, restore] as [UIGestureRecognizer] {
            recognizer.delegate = self
            view.addGestureRecognizer(recognizer)
        }
    }

    /// The swipes take the pointers and fingers the scroll view's pan takes (InkInput.apply).
    func follow(_ pan: UIPanGestureRecognizer) {
        for swipe in [forward, back] {
            swipe.allowedTouchTypes = pan.allowedTouchTypes
            swipe.numberOfTouchesRequired = pan.minimumNumberOfTouches
        }
    }

    @objc private func swiped(_ recognizer: UISwipeGestureRecognizer) {
        turned(recognizer.direction == .left ? 1 : -1)
    }

    @objc private func tapped() {
        restored()
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        gestureRecognizer === restore ? restores() : swipes()
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}

/// The keys and page-turner pedals (which act as keyboards) in «По страницам»: the right and down arrows and Page Down
/// forward, the left and up arrows and Page Up back. Only while nothing is typed in (Typing), so a field's keys stay its
/// own; in «Лентой» and in Expand the keys do what they did.
struct PageTurnKeys: View {
    @ObservedObject var score: ScoreController
    @ObservedObject private var typing = Typing.shared

    static let keys: [(KeyEquivalent, Int)] = [
        (.rightArrow, 1), (.downArrow, 1), (.pageDown, 1), (.leftArrow, -1), (.upArrow, -1), (.pageUp, -1),
    ]

    var body: some View {
        if !typing.focus.editing {
            Group {
                ForEach(Self.keys.indices, id: \.self) { index in
                    let entry = Self.keys[index]
                    Button("") { score.turn(entry.1) }.keyboardShortcut(entry.0, modifiers: [])
                }
            }
            .frame(width: 0, height: 0)
            .opacity(0)
            .accessibilityHidden(true)
        }
    }
}
