import UIKit

/// The pen on the score and on a PDF's pages (#479 items 7 and 18). The stroke is caught here rather than by PencilKit,
/// and drawn while it is written with the very outline the page then keeps (InkOutline, the page's `outlinePath`), its
/// pressure and its pencil grain, so it looks the same before and after the Pencil lifts. Who writes and who scrolls is
/// InputRules': the gesture takes only the pointers that write, the scroll view's pan only those that scroll, and a finger
/// on a handle of the place or on the cursor is left to it (the stylus writes there, ST-01). A stroke ends where it leaves the
/// host: at the shelf's, a panel's or the page's edge. The eraser shows its ring under the tip (canvas ST-16): its points go to
/// the host as they come, which cuts the marks under it and saves the press when it lifts (BUG-05).
@MainActor
final class InkInput: NSObject, UIGestureRecognizerDelegate {
    let gesture = InkGesture()
    let live = LiveInkView()
    /// The Pencil's double tap and squeeze over the same view (#479 item 8).
    let pencil = PencilGestures()
    private weak var host: UIView?
    private weak var pan: UIPanGestureRecognizer?
    private(set) var rules = InputRules()
    /// The look of the stroke now beginning at a point, in the host's coordinates; nil writes nothing there.
    var style: (CGPoint) -> LiveInkView.Style? = { _ in nil }
    /// A stroke written, its points in the host's coordinates: the host keeps it and then calls `live.dropOldest()`.
    var ended: ([InkSample]) -> Void = { _ in }
    /// Whether the stroke now beginning rubs out instead of writing: the eraser (BUG-05). Such a stroke leaves nothing over
    /// the page; its points go to `rubbed` as they come.
    var rubs: () -> Bool = { false }
    /// The eraser's newest points in the host's coordinates, as they come, the reported ones only (never the predicted:
    /// the eraser takes only where it has been); `lifted` is true once, last, when it lifts or the touch is let go.
    var rubbed: (_ points: [CGPoint], _ lifted: Bool) -> Void = { _, _ in }
    /// The place's handles' centres in the host's coordinates, while they show: a finger there moves the handle and never writes;
    /// the stylus moves it too (StylusLead).
    var handles: () -> [CGPoint] = { [] }
    /// The cursor in the host's coordinates (#495 UX-08), the line from its top to its bottom: a finger there drags it and
    /// never writes; the stylus writes there.
    var heads: () -> [HeadGrip] = { [] }
    /// Whether no stroke begins at a point in the host's coordinates: the next page's top half shown over the page («Половина
    /// страницы заранее», v1.7 e-5), a picture of a page not turned to yet, whose press shows that page whole instead.
    var refuses: (CGPoint) -> Bool = { _ in false }
    /// A stroke began (true) or ended (false), by the Pencil or a finger: the host keeps the music still under it (#521 10).
    var penDown: (Bool) -> Void = { _ in }
    private var writing: LiveInkView.Style?
    /// The eraser is down, and how many of its points have gone to `rubbed`.
    private var rubbing = false
    private var rubbedCount = 0
    /// A stroke is being written (the page's swipes turn nothing meanwhile, ScoreController), whether the scroll view's pan was
    /// let go for it (and how it was), and what gives it back once the palm is no longer in the way.
    private(set) var down = false
    private var heldStill: Bool?
    private var givesBack: Task<Void, Never>?
    /// The host holds the page's zoom (the music playing in «По страницам», spec score-reading §4.2): the pinch is let go
    /// until it says so, as during a stroke. This is the pinch's one writer (`holdPinch`). While held, each time the host
    /// says so again (every position the music reports) the pinch is let go again, should WebKit have taken it back as it
    /// updates its scroll view (decision 22).
    var pinchHeld = false {
        didSet {
            if pinchHeld || pinchHeld != oldValue { holdPinch() }
        }
    }

    /// Whether a finger never writes: the iPad's setting «Only draw with Apple Pencil», read when asked.
    static var stylusPreferred: Bool { UIPencilInteraction.prefersPencilOnlyDrawing }

    func attach(to host: UIView, pan: UIPanGestureRecognizer?) {
        live.frame = host.bounds
        live.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(live)
        gesture.addTarget(self, action: #selector(drew(_:)))
        gesture.delegate = self
        host.addGestureRecognizer(gesture)
        let interaction = UIPencilInteraction()
        interaction.delegate = pencil
        host.addInteraction(interaction)
        self.host = host
        self.pan = pan
        apply(rules)
    }

    /// Takes the rules: the pen's gesture for the pointers that write a stroke (the colour bars' colour through the page,
    /// InputRules.inks), the pan for those that scroll.
    func apply(_ rules: InputRules) {
        self.rules = rules
        let writers = InputRules.Pointer.allCases.filter { rules.inks($0) }
        gesture.allowedTouchTypes = writers.flatMap(Self.touchTypes)
        gesture.isEnabled = !writers.isEmpty
        guard let pan else { return }
        let scrollers = InputRules.Pointer.allCases.filter { rules.scrolls($0) }
        pan.allowedTouchTypes = scrollers.flatMap(Self.touchTypes) + [NSNumber(value: UITouch.TouchType.indirectPointer.rawValue)]
        pan.minimumNumberOfTouches = rules.scrollFingers
    }

    /// Whether a tap of a touch of the type is left to the page: its pointer does not write, and no stroke is being written
    /// beside it.
    func leaves(_ type: UITouch.TouchType) -> Bool {
        !down && rules.taps(Self.pointer(type))
    }

    private static func pointer(_ type: UITouch.TouchType) -> InputRules.Pointer {
        type == .pencil ? .stylus : .finger
    }

    private static func touchTypes(_ pointer: InputRules.Pointer) -> [NSNumber] {
        [NSNumber(value: (pointer == .finger ? UITouch.TouchType.direct : .pencil).rawValue)]
    }

    @objc private func drew(_ recognizer: InkGesture) {
        if recognizer.state == .began { hold(true, pencil: recognizer.byPencil) }
        defer {
            if recognizer.state != .began && recognizer.state != .changed { hold(false, pencil: recognizer.byPencil) }
        }
        switch recognizer.state {
        case .began, .changed:
            if writing == nil, !rubbing, let first = recognizer.samples.first {
                if rubs() {
                    rubbing = true
                    rubbedCount = 0
                } else {
                    writing = style(first.point)
                }
            }
            if rubbing {
                rub(recognizer, lifted: false)
                return
            }
            guard let writing else { return }
            live.show(recognizer.samples + recognizer.predicted, style: writing)
        case .ended:
            if rubbing {
                rub(recognizer, lifted: true)
                return
            }
            written(recognizer.samples)
        case .cancelled where writing != nil && Self.stays(recognizer.samples, byPencil: recognizer.byPencil):
            written(recognizer.samples)
        default:
            // A touch let go (a second finger came) keeps what the eraser took: the page already shows it so.
            if rubbing { rub(recognizer, lifted: true) }
            writing = nil
            live.clear()
        }
    }

    /// The stroke being written is none: it leads something on the page (StylusLead), and what it drew goes. The host's `style` gives
    /// it no look from here on.
    func letGo() {
        guard writing != nil else { return }
        writing = nil
        live.clear()
    }

    /// Whether a stroke whose touch the iPad took back is kept (E-stylus-25): the stylus's, once it is a line. A finger's goes,
    /// as a second finger beside it scrolls, and so does a dot, which nobody lifted.
    static func stays(_ samples: [InkSample], byPencil: Bool) -> Bool {
        byPencil && !InkSample.isDot(samples, within: PolkaStylusMeasure.stroke)
    }

    /// The stroke is written: it stays over the page while the host keeps it.
    private func written(_ samples: [InkSample]) {
        guard let writing else { return }
        self.writing = nil
        live.show(samples, style: writing)
        live.finish()
        ended(samples)
    }

    /// A gesture belongs to one tool (#521 10): while the Pencil writes or rubs out, the music under it stays still. The
    /// scroll view's pan and pinch let go of a palm or a finger beside the Pencil and take none until it lifts and the kit's
    /// `stylus-palm` after it (ST-01), and a scroll still gliding stops, so a stroke never moves the score: a resting palm is
    /// a finger to the pan. A finger writing (an iPad without a stylus) keeps the rule of before: a second finger lets its
    /// stroke go and two fingers scroll. The host hears every stroke begin and end, so playback does not move the page under
    /// the pen either. Called by the pen's gesture as a stroke begins and ends (`drew`); sets `down` and starts a timer.
    func hold(_ on: Bool, pencil: Bool) {
        guard on != down else { return }
        down = on
        if on, pencil, let pan {
            let scroll = pan.view as? UIScrollView
            if let scroll, scroll.isDecelerating { scroll.setContentOffset(scroll.contentOffset, animated: false) }
            givesBack?.cancel()
            heldStill = heldStill ?? pan.isEnabled
            pan.isEnabled = false
            holdPinch()
        } else if !on, let held = heldStill {
            givesBack = Task { [weak self] in
                try? await Task.sleep(for: .seconds(PolkaStylusMeasure.palm))
                guard let self, !Task.isCancelled else { return }
                self.heldStill = nil
                self.pan?.isEnabled = held
                self.holdPinch()
            }
        }
        penDown(on)
    }

    /// The scroll view's pinch: let go while the Pencil writes and while the host holds it (`pinchHeld`).
    private func holdPinch() {
        (pan?.view as? UIScrollView)?.pinchGestureRecognizer?.isEnabled = heldStill == nil && !pinchHeld
    }

    /// Hands the eraser's points not handed yet to `rubbed`, and, when it lifts, ends the press.
    private func rub(_ recognizer: InkGesture, lifted: Bool) {
        let points = recognizer.samples.dropFirst(rubbedCount).map(\.point)
        rubbedCount = recognizer.samples.count
        if lifted {
            rubbing = false
            rubbedCount = 0
        }
        live.erases(at: lifted ? nil : recognizer.samples.last?.point)
        if !points.isEmpty || lifted { rubbed(points, lifted) }
    }

    // MARK: - UIGestureRecognizerDelegate

    /// A finger on a handle of the place or on the cursor (its 44 pt target) moves it; the stylus that writes writes there too
    /// (InputRules.inkTakes), so a stroke never moves an edge of the place. Nothing writes where the host `refuses` it.
    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard recognizer === gesture, let host else { return true }
        let at = touch.location(in: host)
        if refuses(at) { return false }
        return rules.inkTakes(Self.pointer(touch.type), onHandle: InputRules.reaches(handles(), at) || InputRules.reaches(grips: heads(), at))
    }

    /// Two fingers scroll and pinch beside a finger writing, which then lets its stroke go.
    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        other === pan || other is UIPinchGestureRecognizer
    }
}
