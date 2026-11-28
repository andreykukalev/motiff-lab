import SwiftUI
import UIKit
import WebKit

/// ScoreController's part of «Вид страницы» (ADR 0036 section 3, spec score-reading §4, v1.7 e-3): the page is told the
/// view for the screen's shape (`showPageView`), and in «По страницам» it is turned from Swift by a swipe of what scrolls,
/// a key or a pedal (`TurningWebView`) and VoiceOver (`turn`); the page turns itself at a tap at the screen's edge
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
        if view.turning != .pages { ink.pinchHeld = false }
        guard shown else { return }
        Task { await sendPageViewNow() }
        focusPage()
    }

    /// In «По страницам» the page takes the keyboard's keys whenever nothing is typed in, so a key or a pedal turns it
    /// before the player first touches it (`TurningWebView.keyCommands`); a field that takes the focus keeps it.
    func focusPage() {
        guard shown, turnsPages, !Typing.shared.focus.editing, !webView.isFirstResponder else { return }
        webView.becomeFirstResponder()
    }

    func sendPageViewNow() async {
        guard let pageViewWanted else { return }
        await scorePage.send(.pageView, pageViewWanted.onScreenPages(largerNotes.shown != nil).page)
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

    /// While the music plays in «По страницам» a pinch does not change the layout (spec §4.2): the pen's input holds it,
    /// the pinch's one writer, which changes it only when this changes (InkInput.pinchHeld).
    func holdPinchWhilePlaying(_ playing: Bool) {
        ink.pinchHeld = playing && turnsPages
    }
}

/// The keys and page-turner pedals (which act as keyboards) in «По страницам»: the right and down arrows and Page Down
/// forward, the left and up arrows and Page Up back.
enum PageTurnKey {
    static let keys: [(input: String, by: Int)] = [
        (UIKeyCommand.inputRightArrow, 1), (UIKeyCommand.inputDownArrow, 1), (UIKeyCommand.inputPageDown, 1),
        (UIKeyCommand.inputLeftArrow, -1), (UIKeyCommand.inputUpArrow, -1), (UIKeyCommand.inputPageUp, -1),
    ]

    /// Which way a key turns; 0 for any other.
    static func by(_ input: String?) -> Int {
        keys.first { $0.input == input }?.by ?? 0
    }
}

/// The score's web view, which takes the page-turn keys (`PageTurnKey`) while `turns` says so («По страницам», outside
/// Expand, nothing typed in), ahead of WebKit's own scrolling by the same keys. A field with the focus is the first
/// responder instead, so its keys stay its own; in «Лентой» the keys do what the web view does with them, as before.
final class TurningWebView: WKWebView {
    var turns: () -> Bool = { false }
    var turned: (Int) -> Void = { _ in }

    override var keyCommands: [UIKeyCommand]? {
        let own = super.keyCommands ?? []
        guard turns(), !Typing.shared.focus.editing else { return own }
        return own + PageTurnKey.keys.map { key in
            let command = UIKeyCommand(input: key.input, modifierFlags: [], action: #selector(turnKey(_:)))
            command.wantsPriorityOverSystemBehavior = true
            return command
        }
    }

    @objc private func turnKey(_ command: UIKeyCommand) {
        turned(PageTurnKey.by(command.input))
    }
}

/// The gestures over the score's web view that turn the pages (`ScoreController.turn`): a swipe left or right by what
/// scrolls the page (InputRules: the same pointers and fingers as the scroll view's pan, so a stroke of the pen never
/// turns), only in «По страницам», at the chosen size, outside Expand and while no stroke is being written (a palm beside
/// the Pencil, InkInput.down); and two fingers tapped twice, which bring the chosen size back. Each recognises beside every other gesture.
@MainActor
final class PageTurnGestures: NSObject, UIGestureRecognizerDelegate {
    private let forward = UISwipeGestureRecognizer()
    private let back = UISwipeGestureRecognizer()
    private let restore = UITapGestureRecognizer()
    /// Whether a swipe turns now, and whether two fingers tapped twice bring the size back.
    var swipes: () -> Bool = { false }
    /// The selection's and the playheads' handles in the web view's coordinates (InkInput.handles, heads): a swipe that
    /// starts on one is the handle's drag (PLAY-02, SEL-04), never a turn.
    var handles: () -> [CGPoint] = { [] }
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

    /// A swipe takes no touch on a handle (`takes`).
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        gestureRecognizer === restore || Self.takes(touch.location(in: gestureRecognizer.view), beside: handles())
    }

    /// Whether a swipe takes a touch at `point`: not within a handle's reach (InputRules.reaches, as the pen's gesture).
    static func takes(_ point: CGPoint, beside handles: [CGPoint]) -> Bool {
        !InputRules.reaches(handles, point)
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        gestureRecognizer === restore ? restores() : swipes()
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}
