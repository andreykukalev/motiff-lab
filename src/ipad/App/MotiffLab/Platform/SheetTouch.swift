import UIKit
import UIKit.UIGestureRecognizerSubclass

/// A finger's touch of a sheet, the notes' pages, a PDF's, clean paper or a list (PolkaListTouch), told from a flick and a
/// lead of it (kit rules, «Зоны касания и жесты»; IN-01). On the music stand a finger always slips a little, and iPadOS
/// scrolls from ten points on: a touch that slipped less than `touch-slop` is still a touch, the sheet goes with the finger
/// and comes back (`touch-return`). It recognises nothing itself and stops no other gesture, so the scroll views, the
/// swipes and the page inside a web view work as without it. Held by the view it is put on.
@MainActor
final class SheetTouch: UIGestureRecognizer, UIGestureRecognizerDelegate {
    /// Touched, at the point of the view where the finger came down, and whether the finger was held there (`hold`), which
    /// empty paper does not answer (kit rules, «Скрыть панели»); the sheet stands again as it stood then.
    var touched: (CGPoint, _ held: Bool) -> Void = { _, _ in }
    /// Flicked, at the finger's speed in points a second.
    var flicked: (CGVector) -> Void = { _ in }
    /// The finger had led the sheet, which stands again as it stood: whatever the finger came down on, at the point, let its
    /// press go meanwhile. Told before `touched`.
    var returned: (CGPoint) -> Void = { _ in }
    /// Whether a touch of the type counts now: not the pen's nor a pointer's that writes.
    var takes: (UITouch.TouchType) -> Bool = { _ in true }

    /// What the system takes for a hold.
    static let hold = UILongPressGestureRecognizer().minimumPressDuration

    private var way: FingerWay?
    private var down = CGPoint.zero
    private var fingers = 0
    /// What scrolls under the finger.
    private var sheets: [LedSheet] = []
    /// The finger stopped a sheet on its way, and does no more than that.
    private var stopped = false

    init() {
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesEnded = false
        delegate = self
    }

    /// Whether a finger that went `slip` at its farthest, at `speed` as it lifted, touched the sheet: always while iPadOS does
    /// not scroll yet, and up to `touch-slop` unless it flicked.
    static func isTouch(slip: CGFloat, speed: CGFloat) -> Bool {
        slip < PolkaMeasure.dragStart || (slip < PolkaBehavior.touchSlop && speed < PolkaTouchMeasure.flick)
    }

    /// Whether a touch of the type is heard at all; the stylus's is never one (kit rules, «Жесты»; ST-01).
    func hears(_ type: UITouch.TouchType) -> Bool {
        type != .pencil && takes(type)
    }

    /// Asked of each finger before any gesture hears of it, so before the scroll view stops for it.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard hears(touch.type) else { return false }
        if fingers == 0 {
            let over = touch.view.map { Array(sequence(first: $0) { $0.superview }) } ?? []
            sheets = over.compactMap { $0 as? UIScrollView }.map { LedSheet($0) }
            stopped = sheets.contains { $0.scroll.isDecelerating }
        }
        return true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        fingers += touches.count
        guard fingers == 1, let touch = touches.first else {
            way = nil
            return
        }
        down = touch.location(in: view)
        way = FingerWay(from: touch.location(in: nil), at: touch.timestamp)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first { way?.goes(to: touch.location(in: nil), at: touch.timestamp) }
        follow()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first { way?.goes(to: touch.location(in: nil), at: touch.timestamp) }
        lifted(touches.count)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        way = nil
        lifted(touches.count)
    }

    override func reset() {
        super.reset()
        (way, fingers) = (nil, 0)
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    private func follow() {
        for index in sheets.indices { sheets[index].follow() }
    }

    private func lifted(_ count: Int) {
        fingers -= count
        guard fingers <= 0 else { return }
        if let way, !stopped { ends(way) }
        way = nil
        state = .failed
    }

    private func ends(_ way: FingerWay) {
        let speed = way.speed
        guard Self.isTouch(slip: way.slip, speed: hypot(speed.dx, speed.dy)) else {
            if hypot(speed.dx, speed.dy) >= PolkaTouchMeasure.flick { flicked(speed) }
            return
        }
        follow()
        let (down, led) = (self.down, sheets.filter { $0.led })
        let held = way.time >= Self.hold
        guard !led.isEmpty else { return touched(down, held) }
        // Once the scroll view's own gesture has ended too, which would send the sheet on.
        DispatchQueue.main.async { [self] in
            for sheet in led { sheet.comesBack() }
            returned(down)
            touched(down, held)
        }
    }
}

/// What scrolls under a finger, from the finger's coming down on. Only the sheet the finger itself led comes back after a
/// touch: the music, a pedal or a bar held at the screen's edge may move it under a finger that rests, and it stays there.
@MainActor
struct LedSheet {
    let scroll: UIScrollView
    /// Where it stood as the finger came down.
    private let offset: CGPoint
    /// Whether the finger has led it.
    private(set) var led = false

    init(_ scroll: UIScrollView) {
        (self.scroll, offset) = (scroll, scroll.contentOffset)
    }

    /// Asked as the finger moves and as it lifts, when the scroll view's own gesture may have ended already.
    mutating func follow() {
        led = led || [.began, .changed, .ended].contains(scroll.panGestureRecognizer.state)
    }

    /// Brings it back to where it stood.
    func comesBack() {
        guard scroll.contentOffset != offset else { return }
        scroll.setContentOffset(scroll.contentOffset, animated: false)
        let time = UIAccessibility.isReduceMotionEnabled ? 0 : PolkaBehavior.touchReturn
        UIView.animate(withDuration: time, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
            scroll.contentOffset = offset
        }
    }
}

/// A finger's way over the glass in the window's points, by the touch's own clock, so that a busy main thread makes nothing
/// slower: how far it was from where it came down, and how fast it goes.
struct FingerWay {
    private let start: CGPoint
    private let began: TimeInterval
    private var last: [(place: CGPoint, time: TimeInterval)]
    /// The farthest it was from where it came down.
    private(set) var slip: CGFloat = 0
    /// The last moments the speed is taken over: a finger that rested before it lifted flicked nothing.
    private static let moments: TimeInterval = 0.08

    init(from place: CGPoint, at time: TimeInterval) {
        (start, began) = (place, time)
        last = [(place, time)]
    }

    mutating func goes(to place: CGPoint, at time: TimeInterval) {
        slip = max(slip, hypot(place.x - start.x, place.y - start.y))
        last.append((place, time))
        last.removeAll { $0.time < time - Self.moments }
    }

    /// How long the finger has been down.
    var time: TimeInterval { (last.last?.time ?? began) - began }

    /// Points a second, over the last moments.
    var speed: CGVector {
        guard let from = last.first, let to = last.last, to.time > from.time else { return .zero }
        let time = to.time - from.time
        return CGVector(dx: (to.place.x - from.place.x) / time, dy: (to.place.y - from.place.y) / time)
    }
}
