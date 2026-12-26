import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// The trial's ear on one list (TouchProbe): follows every finger from its coming down to its lift, and does what the way
/// chosen says.
@MainActor
final class ProbeListener: NSObject, UIGestureRecognizerDelegate {
    private let name: String
    private weak var scroll: UIScrollView?
    private let ear = ProbeEar()
    private let gate = ProbeGate()
    private let probe = TouchProbe.shared
    private var row: ProbeRowView?
    /// The row's action as the finger came down on it.
    private var action: (() -> Void)?
    private var offset = CGPoint.zero
    /// A touch that stops a list on its way is no tap.
    private var stopped = false

    init(name: String, scroll: UIScrollView) {
        self.name = name
        self.scroll = scroll
        super.init()
        for recognizer in [ear, gate] as [UIGestureRecognizer] {
            recognizer.cancelsTouchesInView = false
            recognizer.delaysTouchesEnded = false
            recognizer.allowedTouchTypes = [UITouch.TouchType.direct.rawValue as NSNumber]
            recognizer.delegate = self
            scroll.addGestureRecognizer(recognizer)
        }
        gate.pan = scroll.panGestureRecognizer
        scroll.panGestureRecognizer.require(toFail: gate)
        ear.began = { [weak self] in self?.began(at: $0) }
        ear.lifted = { [weak self] in self?.lifted($0) }
    }

    func stop() {
        scroll?.removeGestureRecognizer(ear)
        scroll?.removeGestureRecognizer(gate)
    }

    private func began(at point: CGPoint) {
        guard let scroll else { return }
        probe.began()
        offset = scroll.contentOffset
        stopped = scroll.isDecelerating
        row = Self.row(at: point, in: scroll)
        action = row?.action
    }

    private func lifted(_ path: ProbePath?) {
        let (action, on) = (self.action, row != nil && self.action != nil)
        (self.action, row) = (nil, nil)
        guard let path, !stopped, on else { return probe.ended(nil) }
        let tap = probe.isTap(slip: path.slip, speed: path.speed)
        if tap && probe.way == .follows {
            // After the list's own pan has ended, which would send it on.
            Task {
                back()
                if let action { probe.act(action) }
            }
        }
        probe.ended(TouchProbe.Touch(list: name, slip: path.slip, speed: path.speed, tap: tap))
    }

    /// The list goes back to where it stood as the finger came down.
    private func back() {
        guard let scroll, scroll.contentOffset != offset else { return }
        scroll.setContentOffset(scroll.contentOffset, animated: false)
        UIView.animate(withDuration: PolkaBehavior.touchReturn, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) { [offset] in
            scroll.contentOffset = offset
        }
    }

    /// The smallest row under the point, in the window's coordinates.
    private static func row(at point: CGPoint, in view: UIView) -> ProbeRowView? {
        var found: ProbeRowView?
        var left = [view]
        while let next = left.popLast() {
            if let row = next as? ProbeRowView, row.window != nil, row.convert(row.bounds, to: nil).contains(point),
               found.map({ row.bounds.width * row.bounds.height < $0.bounds.width * $0.bounds.height }) ?? true {
                found = row
            }
            left.append(contentsOf: next.subviews)
        }
        return found
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}

/// A finger's way: the farthest it was from where it came down, and its speed over its last moments.
@MainActor
struct ProbePath {
    private let start: CGPoint
    private var last: [(place: CGPoint, time: TimeInterval)]
    private(set) var slip: CGFloat = 0
    /// How long before the lift the speed is taken from.
    private static let window: TimeInterval = 0.08

    init(_ touch: UITouch) {
        start = touch.location(in: nil)
        last = [(start, touch.timestamp)]
    }

    mutating func go(_ touch: UITouch) {
        let place = touch.location(in: nil)
        slip = max(slip, hypot(place.x - start.x, place.y - start.y))
        last.append((place, touch.timestamp))
        last.removeAll { $0.time < touch.timestamp - Self.window }
    }

    /// Points a second.
    var speed: CGFloat {
        guard let first = last.first, let end = last.last, end.time > first.time else { return 0 }
        return hypot(end.place.x - first.place.x, end.place.y - first.place.y) / (end.time - first.time)
    }
}

/// Hears the whole of a one-finger touch, whatever else recognises it, and recognises nothing itself.
private final class ProbeEar: UIGestureRecognizer {
    var began: (CGPoint) -> Void = { _ in }
    /// The finger's way; nil when it was no touch of one finger.
    var lifted: (ProbePath?) -> Void = { _ in }
    private var path: ProbePath?
    private var fingers = 0

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        fingers += touches.count
        guard fingers == 1, let touch = touches.first else {
            path = nil
            return
        }
        path = ProbePath(touch)
        began(touch.location(in: nil))
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first { path?.go(touch) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first { path?.go(touch) }
        over(path, touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { over(nil, touches) }

    private func over(_ path: ProbePath?, _ touches: Set<UITouch>) {
        fingers -= touches.count
        guard fingers <= 0 else { return }
        lifted(path)
        state = .failed
    }

    override func reset() {
        super.reset()
        (path, fingers) = (nil, 0)
    }

    override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
}

/// Way «Б»: while it has not failed the list's pan waits for it, so the list stands until the finger is past the limit or
/// goes fast. In way «А» it fails at once.
private final class ProbeGate: UIGestureRecognizer {
    weak var pan: UIGestureRecognizer?
    private var path: ProbePath?

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard TouchProbe.shared.way == .stands, path == nil, touches.count == 1, let touch = touches.first else {
            state = .failed
            return
        }
        path = ProbePath(touch)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = touches.first else { return }
        path?.go(touch)
        if let path, !TouchProbe.shared.isTap(slip: path.slip, speed: path.speed) { state = .failed }
    }

    /// Lifted within the limit: recognised, so the pan never begins.
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { state = .ended }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { state = .failed }

    override func reset() {
        super.reset()
        path = nil
    }

    override func canPrevent(_ other: UIGestureRecognizer) -> Bool { other === pan }
    override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
}
