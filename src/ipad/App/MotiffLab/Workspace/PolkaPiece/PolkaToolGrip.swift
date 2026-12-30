import SwiftUI
import UIKit

/// The grip at the end of a tool's card (canvas TL-01; kit `size.tool-grip`): dragged, the card goes with the finger, at once and never
/// as a scroll of the list. «Переместить выше» and «Переместить ниже» are VoiceOver's, and the arrows a keyboard's.
struct PolkaToolGrip: View {
    let tool: PolkaTool
    let text: UIText
    /// It stands on the amber of a card that acts.
    let onAmber: Bool
    let canRise: Bool
    let canSink: Bool
    /// One place up (-1) or down (+1).
    let step: (Int) -> Void
    let drag: (PolkaGripTouch.Phase, CGFloat) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        PolkaSign(.grip, size: CGSize(width: PolkaMeasure.iconLarge, height: PolkaMeasure.iconLarge))
            .foregroundStyle(onAmber ? PolkaColor.onBrass : PolkaColor.textMuted)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .focusable()
            .focused($focused)
            .polkaFocusRing(focused, cornerRadius: PolkaRadius.md)
            // The card cuts off what goes past its edge, the ring too.
            .padding(PolkaSpace.xs)
            .overlay { PolkaGripTouch(act: drag) }
            .onKeyPress(.upArrow) { pressed(-1) }
            .onKeyPress(.downArrow) { pressed(1) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text.format("polkaPiece.tools.move", text[tool.title]))
            .accessibilityActions {
                if canRise { Button(text["polkaPiece.tools.move.up"]) { step(-1) } }
                if canSink { Button(text["polkaPiece.tools.move.down"]) { step(1) } }
            }
            .accessibilityIdentifier("ml-tools-grip-\(tool.rawValue)")
    }

    private func pressed(_ by: Int) -> KeyPress.Result {
        step(by)
        return .handled
    }
}

/// A touch on a grip, told from where it comes down until it lifts or is taken away, each time with how far down the scroll view's
/// contents it is. Near the top or the foot of what is seen it scrolls them on under it. The scroll view's own pan waits for it.
struct PolkaGripTouch: UIViewRepresentable {
    enum Phase { case began, moved, ended, cancelled }

    let act: (Phase, CGFloat) -> Void

    func makeUIView(context: Context) -> Grip { Grip() }

    func updateUIView(_ grip: Grip, context: Context) { grip.act = act }

    final class Grip: UIView, UIGestureRecognizerDelegate {
        var act: (Phase, CGFloat) -> Void = { _, _ in }
        private let press = UILongPressGestureRecognizer()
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

        @objc private func pressed() {
            switch press.state {
            case .began:
                frames = CADisplayLink(target: self, selector: #selector(frame(_:)))
                frames?.add(to: .main, forMode: .common)
                act(.began, finger)
            case .changed: act(.moved, finger)
            case .ended: finish(.ended)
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

        @objc private func frame(_: CADisplayLink) {
            guard let scroll else { return }
            let seen = scroll.bounds.inset(by: scroll.adjustedContentInset)
            let step = finger < seen.minY + PolkaSize.toolGrip ? -PolkaToolMeasure.scrollStep : finger > seen.maxY - PolkaSize.toolGrip ? PolkaToolMeasure.scrollStep : 0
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
