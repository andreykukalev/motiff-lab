import SwiftUI
import UIKit

/// How the list goes on under a card held at its edge.
enum PolkaGripScroll {
    /// How far in `time` with the finger at `finger` of what is `seen`, `way` from where it came down: only towards the edge it was pulled to.
    static func step(finger: CGFloat, way: CGFloat, seen: ClosedRange<CGFloat>, time: Double) -> CGFloat {
        if way < 0, finger < seen.lowerBound + PolkaSize.toolGrip { return -PolkaToolMeasure.scrollSpeed * time }
        if way > 0, finger > seen.upperBound - PolkaSize.toolGrip { return PolkaToolMeasure.scrollSpeed * time }
        return 0
    }
}

/// A touch on a grip, told from where it comes down until it lifts or is taken away, each time with how far down the scroll view's
/// contents it is. Pulled to the top or the foot of what is seen it scrolls them on under it (PolkaGripScroll). The scroll view's own pan waits
/// for it. One that only touched the grip ends as cancelled.
struct PolkaGripTouch: UIViewRepresentable {
    enum Phase { case began, moved, ended, cancelled }

    let act: (Phase, CGFloat) -> Void

    func makeUIView(context: Context) -> Grip { Grip() }

    func updateUIView(_ grip: Grip, context: Context) { grip.act = act }

    final class Grip: UIView, UIGestureRecognizerDelegate {
        var act: (Phase, CGFloat) -> Void = { _, _ in }
        private let press = UILongPressGestureRecognizer()
        /// Where the finger came down on the screen, and whether it has gone from there.
        private var began: CGFloat = 0
        private var pulled = false
        /// Runs while the grip is held; it holds the grip until it is stopped.
        private var frames: CADisplayLink?

        init() {
            super.init(frame: .zero)
            press.minimumPressDuration = 0
            press.allowableMovement = .infinity
            press.delegate = self
            press.addTarget(self, action: #selector(pressed))
            addGestureRecognizer(press)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        private var scroll: UIScrollView? { sequence(first: self as UIView) { $0.superview }.lazy.compactMap { $0 as? UIScrollView }.first }

        private var finger: CGFloat { press.location(in: scroll).y }

        /// How far the finger is from where it came down, on the screen.
        private var way: CGFloat { press.location(in: nil).y - began }

        @objc private func pressed() {
            switch press.state {
            case .began:
                began = press.location(in: nil).y
                pulled = false
                frames = CADisplayLink(target: self, selector: #selector(frame(_:)))
                frames?.add(to: .main, forMode: .common)
                act(.began, finger)
            case .changed:
                if abs(way) >= PolkaMeasure.dragStart { pulled = true }
                act(.moved, finger)
            case .ended: finish(pulled ? .ended : .cancelled)
            case .cancelled, .failed: finish(.cancelled)
            default: break
            }
        }

        private func finish(_ phase: Phase) {
            guard let frames else { return }
            frames.invalidate()
            self.frames = nil
            act(phase, finger)
        }

        /// The panel closed under the finger.
        override func willMove(toWindow window: UIWindow?) {
            super.willMove(toWindow: window)
            if window == nil { finish(.cancelled) }
        }

        @objc private func frame(_ link: CADisplayLink) {
            guard pulled, let scroll else { return }
            let seen = scroll.bounds.inset(by: scroll.adjustedContentInset)
            let step = PolkaGripScroll.step(finger: finger, way: way, seen: seen.minY...seen.maxY, time: link.targetTimestamp - link.timestamp)
            let top = -scroll.adjustedContentInset.top
            let foot = max(scroll.contentSize.height - seen.height, 0) + top
            let to = min(max(scroll.contentOffset.y + step, top), foot)
            guard step != 0, to != scroll.contentOffset.y else { return }
            scroll.contentOffset.y = to
            act(.moved, finger)
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other.view is UIScrollView
        }
    }
}
