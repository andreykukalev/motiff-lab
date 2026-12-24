import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// Every touch that begins in the window this view is in, told with its place in the window and never taken: the
/// recognizer fails as the touch begins, so the touch goes on to whatever it landed on (the notes scroll, a button
/// acts). For what closes by a touch beside it without eating that touch (the open whole-piece strip, kit «Лист на
/// пюпитре»: «касание мимо закрывает»). Only the watching: what a touch means is the caller's.
struct TouchesBegan: UIViewRepresentable {
    let began: (CGPoint) -> Void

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
        var began: ((CGPoint) -> Void)?

        init() {
            super.init(target: nil, action: nil)
            cancelsTouchesInView = false
            delaysTouchesBegan = false
            delaysTouchesEnded = false
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            if let touch = touches.first {
                began?(touch.location(in: nil))
                var chain: [String] = []
                var next = touch.view
                while let view = next, chain.count < 5 {
                    let own = (view.gestureRecognizers ?? []).map { "\($0.isEnabled ? "" : "off")\(type(of: $0))" }.joined(separator: "+")
                    chain.append("\(type(of: view))[\(own)]\(NSCoder.string(for: view.convert(view.bounds, to: nil)))")
                    next = view.superview
                }
                TouchDiary.note("began@\(Int(touch.location(in: nil).x)).\(Int(touch.location(in: nil).y))<" + chain.joined(separator: "<"))
            }
            state = .failed
        }
    }
}

@MainActor
enum TouchDiary {
    static var lines = ""
    static func note(_ what: String) {
        lines = String((lines + "|" + what.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "=", with: ":")).suffix(1800))
    }
}
