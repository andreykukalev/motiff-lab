import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// Every touch that begins in the window this view is in, told with its place in the window and its type and never taken:
/// the recognizer fails as the touch begins, so the touch goes on to whatever it landed on (the notes scroll, a button
/// acts). For what closes by a touch beside it without eating that touch (the open whole-piece strip, kit «Лист на
/// пюпитре»: «касание мимо закрывает») and for a press that SwiftUI tells with no type (PolkaPress). Only the watching:
/// what a touch means is the caller's.
struct TouchesBegan: UIViewRepresentable {
    let began: (CGPoint, UITouch.TouchType) -> Void

    func makeUIView(context: Context) -> Probe {
        let probe = Probe()
        probe.isUserInteractionEnabled = false
        return probe
    }

    func updateUIView(_ view: Probe, context: Context) {
        view.watcher.began = began
    }

    static func dismantleUIView(_ view: Probe, coordinator: ()) {
        view.detach()
    }

    /// The view that puts the watcher on its window and takes it off as it leaves.
    final class Probe: UIView {
        let watcher = Watcher()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            detach()
            window?.addGestureRecognizer(watcher)
        }

        func detach() {
            watcher.view?.removeGestureRecognizer(watcher)
        }
    }

    final class Watcher: UIGestureRecognizer {
        var began: ((CGPoint, UITouch.TouchType) -> Void)?

        init() {
            super.init(target: nil, action: nil)
            cancelsTouchesInView = false
            delaysTouchesBegan = false
            delaysTouchesEnded = false
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            if let touch = touches.first { began?(touch.location(in: nil), touch.type) }
            state = .failed
        }
    }
}
