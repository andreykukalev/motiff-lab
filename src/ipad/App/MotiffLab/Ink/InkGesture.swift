import UIKit
import UIKit.UIGestureRecognizerSubclass

/// One stroke of the pen as it is written: the touch it began with, every point the iPad reports for it (the Pencil's
/// coalesced touches, up to 240 a second) with its pressure, and the points the iPad predicts, drawn ahead to cut the
/// lag. A second touch lets a finger's stroke go: two fingers scroll. Beside the Pencil writing, a palm or a finger is not
/// heeded: the stroke goes on (#521 10). A stroke that leaves the view ends at its edge (ST-01). One that `waits` follows its touch and
/// begins, with every point since it came down, only when it is told to (InkStray).
final class InkGesture: UIGestureRecognizer {
    private(set) var samples: [InkSample] = []
    private(set) var predicted: [InkSample] = []
    private var tracked: UITouch?
    /// The view the points are in and the stroke ends at the edge of, where it is not the gesture's own.
    weak var sheet: UIView?
    /// Whether a touch only begins a stroke once `goOn` says so.
    var waits = false

    /// Whether the stroke is the Pencil's.
    var byPencil: Bool { tracked?.type == .pencil }

    /// How wide the eraser is in the hand that rubs out (behavior.md, 4.11.9): one size for the stylus, one for a finger, on the
    /// screen, so zooming in takes less of the notes.
    var eraser: CGFloat { byPencil ? PolkaBehavior.eraserSize : PolkaBehavior.eraserSizeFinger }

    /// How far a stylus must lean to a side to tell which, of `lean`'s 1: held nearly upright it tells nothing.
    static let leansFrom = 0.1

    /// How the Pencil leans in the hand: its barrel to the right of its tip above 0, to the left under it, from -1 lying to 1;
    /// 0 upright, and for a finger.
    var lean: Double {
        guard let tracked, tracked.type == .pencil else { return 0 }
        return cos(tracked.azimuthAngle(in: sheet ?? view)) * cos(tracked.altitudeAngle)
    }

    /// Which way the Pencil's barrel lies from its tip; nil where it does not lean enough to tell, and for a finger.
    var barrel: CGFloat? {
        guard let tracked, tracked.type == .pencil else { return nil }
        return Self.barrel(azimuth: tracked.azimuthAngle(in: sheet ?? view), altitude: tracked.altitudeAngle)
    }

    /// The same in degrees on the screen, from its right clockwise.
    static func barrel(azimuth: CGFloat, altitude: CGFloat) -> CGFloat? {
        cos(altitude) >= leansFrom ? azimuth * 180 / .pi : nil
    }

    /// Whether the stylus tells how it is turned round its barrel, which only an Apple Pencil Pro, the one that is squeezed, does.
    var turns: Bool {
        guard #available(iOS 17.5, *), let tracked, tracked.type == .pencil else { return false }
        return tracked.rollAngle != 0
    }

    /// The touch waiting is a stroke of the sheet's.
    func goOn() {
        guard waits, tracked != nil, state == .possible else { return }
        state = .began
    }

    /// For the walk's probe (#939): the stroke's touch as the iPad sees it now, `none` without one, else its phase
    /// (UITouch.Phase: 0 began, 1 moved, 2 stationary, 3 ended, 4 cancelled) and the recognizers it is delivered
    /// to, so a stroke whose end never reached this gesture shows whether the touch ended elsewhere or never ended.
    var trackedTouch: String {
        guard let tracked else { return "none" }
        let names = (tracked.gestureRecognizers ?? []).map { String(describing: type(of: $0)) }
        return "\(tracked.phase.rawValue):\(names.joined(separator: ","))"
    }

    /// No other gesture takes the stylus's stroke away once it is written.
    override func canBePrevented(by other: UIGestureRecognizer) -> Bool { !byPencil }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        if let tracked, tracked.type == .pencil {
            for touch in touches where touch !== tracked {
                ignore(touch, for: event)
            }
            return
        }
        // The palm wrote before the stylus came down, while a finger writes too: the stroke is the stylus's from here.
        if let tracked, let pencil = touches.first(where: { $0.type == .pencil }), state == .began || state == .changed {
            ignore(tracked, for: event)
            self.tracked = pencil
            samples = []
            take(pencil, event)
            state = .changed
            return
        }
        guard tracked == nil, touches.count == 1, let touch = touches.first else {
            state = state == .began || state == .changed ? .cancelled : .failed
            return
        }
        tracked = touch
        take(touch, event)
        if !waits { state = .began }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesMoved(touches, with: event)
        guard let tracked, touches.contains(tracked) else { return }
        let stays = take(tracked, event)
        guard state != .possible else { return }
        state = stays ? .changed : .ended
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesEnded(touches, with: event)
        guard let tracked, touches.contains(tracked) else { return }
        take(tracked, event)
        predicted = []
        state = state == .possible ? .failed : .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesCancelled(touches, with: event)
        if let tracked, !touches.contains(tracked) { return }
        state = state == .began || state == .changed ? .cancelled : .failed
    }

    override func reset() {
        super.reset()
        samples = []
        predicted = []
        tracked = nil
    }

    /// Takes the touch's newest points, those before it left the view; false once it has.
    @discardableResult
    private func take(_ touch: UITouch, _ event: UIEvent) -> Bool {
        let pencil = touch.type == .pencil
        let sample = { (each: UITouch) in InkSample(each.location(in: self.sheet ?? self.view), pressure: InkSample.pressure(force: each.force, pencil: pencil)) }
        let newest = (event.coalescedTouches(for: touch) ?? [touch]).map(sample)
        let within = InkSample.within((sheet ?? view)?.bounds ?? .infinite, newest)
        samples += within
        let stays = within.count == newest.count
        predicted = stays ? (event.predictedTouches(for: touch) ?? []).map(sample) : []
        return stays
    }
}
