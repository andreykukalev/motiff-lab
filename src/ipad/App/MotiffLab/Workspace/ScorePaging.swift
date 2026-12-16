import SwiftUI
import UIKit
import WebKit

/// ScoreController's part of «Вид страницы» (ADR 0036 section 3, spec score-reading §4, v1.7 e-3): the page is told the
/// view for the screen's shape (`showPageView`), and in «По страницам» it is turned from Swift by a key or a pedal
/// (`TurningWebView`) and VoiceOver (`turn`); a finger moves the row of pages itself, the page whole under it, and the row
/// comes to rest on a view (v1.7.1); the page turns itself at a tap at the screen's edge (ipad-page/page-turning.ts) and
/// keeps which view it shows. A pinch still zooms; two fingers tapped twice or «Вернуть
/// размер» bring the chosen size back (`restoreSize`); while the music plays a pinch does not change the layout. One page
/// whole turns first to the next one's top half over it, and while the music plays the page turns itself (page-turning.ts).
extension ScoreController {
    /// Whether the pages turn one view at a time, as the page was last told.
    var turnsPages: Bool { pageViewWanted?.turning == .pages }

    /// Whether a pinch has zoomed the page in from the chosen size.
    var zoomed: Bool {
        let scroll = webView.scrollView
        return scroll.zoomScale > scroll.minimumZoomScale * 1.01
    }

    /// Tells the page the view for the screen's shape, now and after every render; in «По страницам» a finger's drag that
    /// starts across stays across, so the page under it never drifts up or down on the way to the next one.
    func showPageView(_ view: PageViewSettings.Shown) {
        pageViewWanted = view
        ProbeCounts.shared.mark("view-\(view.size)")
        webView.scrollView.isDirectionalLockEnabled = view.turning == .pages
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

    /// Whether a turn from Swift (a key, a pedal, VoiceOver) turns now: in «По страницам», outside Expand, which
    /// stays on its passage, and while no stroke is being written, so the stroke stays on its page's bars (#521 10,
    /// E-score-9; the PDF's alike, E-pdf-6).
    var turnsNow: Bool { turnsPages && !focusModel.focused && !ink.down }

    /// Turns `by` views forward (1) or back (-1) in «По страницам», at the chosen size: zoomed in, the size comes back
    /// first. Nothing unless it `turnsNow`.
    func turn(_ by: Int) {
        guard shown, turnsNow else { return }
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

    /// No stroke begins on the next page's top half shown over the page («Половина страницы заранее», `aheadArea`): it is
    /// a picture of a page not turned to yet, and a press there shows that page whole (page-ahead.ts).
    func refusesInk(at point: CGPoint) -> Bool {
        aheadArea.map { inView($0).contains(point) } ?? false
    }

    /// While the music plays in «По страницам» a pinch does not change the layout (spec §4.2): the pen's input holds it,
    /// the pinch's one writer, which lets it go again with every position the music reports while held (decision 22),
    /// and gives it back once when this goes false (InkInput.pinchHeld).
    func holdPinchWhilePlaying(_ playing: Bool) {
        ink.pinchHeld = playing && turnsPages
    }
}

/// The score's web view, which takes the page-turn keys (`pageKeys`) while they turn («По страницам», outside Expand,
/// nothing typed in), ahead of WebKit's own scrolling by the same keys. A field with the focus is the first responder
/// instead, so its keys stay its own; in «Лентой» the keys do what the web view does with them, as before.
final class TurningWebView: WKWebView {
    let pageKeys = PageTurnKey(typing: { Typing.shared.focus.editing })

    override var keyCommands: [UIKeyCommand]? {
        pageKeys.commands(super.keyCommands, action: #selector(turnKey(_:)))
    }

    @objc private func turnKey(_ command: UIKeyCommand) {
        pageKeys.press(command)
    }
}
