import UIKit

/// The sheet kept still under the stylus (#521 10): its scroll view's pan and pinch let go of a palm or a finger beside the Pencil and
/// take none until it lifts and the kit's `stylus-palm` after it (ST-01), and a scroll still gliding stops.
@MainActor
final class SheetStill {
    private(set) weak var pan: UIPanGestureRecognizer?
    /// How the pan was before it was let go; nil while it is not.
    private var held: Bool?
    private var givesBack: Task<Void, Never>?
    /// The host holds the page's zoom (the music playing in «По страницам», spec score-reading §4.2): the pinch is let go
    /// until it says so, as during a stroke. This type is the pinch's one writer (`holdPinch`). While held, each time the host
    /// says so again (every position the music reports) the pinch is let go again, should WebKit have taken it back as it
    /// updates its scroll view (decision 22).
    var pinchHeld = false {
        didSet {
            if pinchHeld || pinchHeld != oldValue { holdPinch() }
        }
    }

    func follow(_ pan: UIPanGestureRecognizer?) {
        self.pan = pan
    }

    /// The Pencil writes: the sheet stands.
    func hold() {
        guard let pan else { return }
        let scroll = pan.view as? UIScrollView
        if let scroll, scroll.isDecelerating { scroll.setContentOffset(scroll.contentOffset, animated: false) }
        givesBack?.cancel()
        held = held ?? pan.isEnabled
        pan.isEnabled = false
        holdPinch()
    }

    /// It lifted: the sheet moves again a while later. Starts a timer; nothing where the sheet was not held.
    func letGo() {
        guard let held else { return }
        givesBack = Task { [weak self] in
            try? await Task.sleep(for: .seconds(PolkaStylusMeasure.palm))
            guard let self, !Task.isCancelled else { return }
            self.held = nil
            self.pan?.isEnabled = held
            self.holdPinch()
        }
    }

    /// The scroll view's pinch: let go while the Pencil writes and while the host holds it (`pinchHeld`).
    private func holdPinch() {
        (pan?.view as? UIScrollView)?.pinchGestureRecognizer?.isEnabled = held == nil && !pinchHeld
    }
}
