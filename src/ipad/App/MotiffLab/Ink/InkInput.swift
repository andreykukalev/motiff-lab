import UIKit

/// The pen on the score and on a PDF's pages (#479 items 7 and 18). The stroke is caught here rather than by PencilKit,
/// and drawn while it is written with the very outline the page then keeps (InkOutline, the page's `outlinePath`), its
/// pressure and its pencil grain, so it looks the same before and after the Pencil lifts. Who writes and who scrolls is
/// InputRules': the gesture takes only the pointers that write, the scroll view's pan only those that scroll. A stroke ends where it leaves the
/// host: at the shelf's, a panel's or the page's edge. The eraser shows its ring under the tip (canvas ST-16): its points go to
/// the host as they come, which cuts the marks under it and saves the press when it lifts (BUG-05).
@MainActor
final class InkInput: NSObject, UIGestureRecognizerDelegate {
    let gesture = InkGesture()
    let live = LiveInkView()
    /// The Pencil's double tap and squeeze over the same view (#479 item 8).
    let pencil = PencilGestures()
    /// A stroke begun beside a bar's button, and the stylus over the glass.
    private let stray = InkStray()
    let hover = InkHover()
    private let sheet = SheetStill()
    private(set) weak var host: UIView?
    private(set) var rules = InputRules()
    /// The look of the stroke now beginning at a point, in the host's coordinates; nil writes nothing there.
    var style: (CGPoint) -> LiveInkView.Style? = { _ in nil }
    /// A stroke written, its points in the host's coordinates: the host keeps it and then calls `live.dropOldest()`.
    var ended: ([InkSample]) -> Void = { _ in }
    /// Whether the stroke now beginning rubs out instead of writing: the eraser (BUG-05). Such a stroke leaves nothing over
    /// the page; its points go to `rubbed` as they come.
    var rubs: () -> Bool = { false }
    /// The eraser's newest points in the host's coordinates, as they come, the reported ones only (never the predicted:
    /// the eraser takes only where it has been), and how far round them its ring reaches; `lifted` is true once, last, when it
    /// lifts or the touch is let go; `press` is all of the press so far.
    var rubbed: (_ points: [CGPoint], _ reach: CGFloat, _ lifted: Bool, _ press: [InkSample]) -> Void = { _, _, _, _ in }
    /// The eraser's press was none (`letGo`): what it took comes back.
    var unrubbed: () -> Void = {}
    /// The place's handles' centres in the host's coordinates, while they show: the stylus moves one it comes down on (StylusLead).
    var handles: () -> [CGPoint] = { [] }
    /// The cursor in the host's coordinates (#495 UX-08), the line from its top to its bottom.
    var heads: () -> [HeadGrip] = { [] }
    /// Whether no stroke begins at a point in the host's coordinates: the next page's top half shown over the page («Половина
    /// страницы заранее», v1.7 e-5), a picture of a page not turned to yet, whose press shows that page whole instead.
    var refuses: (CGPoint) -> Bool = { _ in false }
    /// No stroke begins anywhere, and the pointers that write do nothing else: the piece is opening again from its file (`PieceFileKeeper.rest`).
    var rests = false
    /// A stroke began (true) or ended (false), by the Pencil or a finger: the host keeps the music still under it (#521 10).
    var penDown: (_ down: Bool, _ pencil: Bool) -> Void = { _, _ in }
    private var writing: LiveInkView.Style?
    /// How many of the eraser's points have gone to `rubbed` while it is down; nil while it is not.
    private var rubbing: Int?
    /// A stroke is being written (the page's swipes turn nothing meanwhile, ScoreController).
    var down: Bool { holder != nil }
    /// Whose the stroke being written is.
    private var holder: InputRules.Pointer?
    /// The host holds the page's zoom (SheetStill).
    var pinchHeld: Bool {
        get { sheet.pinchHeld }
        set { sheet.pinchHeld = newValue }
    }

    /// The stroke written now, wherever it began.
    var stroke: InkGesture { stray.gesture.state == .began || stray.gesture.state == .changed ? stray.gesture : gesture }

    /// Whether a finger never writes: the iPad's setting «Only draw with Apple Pencil», read when asked.
    static var stylusPreferred: Bool { UIPencilInteraction.prefersPencilOnlyDrawing }

    func attach(to host: UIView, pan: UIPanGestureRecognizer?) {
        live.frame = host.bounds
        live.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.addSubview(live)
        follow(self, #selector(drew(_:)))
        gesture.delegate = self
        host.addGestureRecognizer(gesture)
        stray.writes = { [weak self] point in self.map { $0.rules.writes(.stylus) && $0.mayBegin(at: point) } ?? false }
        stray.follow(host)
        live.inWindow = { [stray] in stray.moved(to: $0) }
        stray.moved(to: host.window)
        hover.attach(to: host, drawing: live)
        let interaction = UIPencilInteraction()
        interaction.delegate = pencil
        host.addInteraction(interaction)
        self.host = host
        sheet.follow(pan)
        apply(rules)
    }

    /// Whoever else hears the strokes, as the gesture's state changes (StylusLead, StylusPalette).
    func follow(_ target: AnyObject, _ action: Selector) {
        for gesture in [gesture, stray.gesture] { gesture.addTarget(target, action: action) }
    }

    /// Takes the rules: the pen's gesture for the pointers that write, the pan for those that scroll.
    func apply(_ rules: InputRules) {
        self.rules = rules
        let writers = InputRules.Pointer.allCases.filter { rules.writes($0) }
        gesture.allowedTouchTypes = writers.flatMap(Self.touchTypes)
        gesture.isEnabled = !writers.isEmpty
        guard let pan = sheet.pan else { return }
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
        if recognizer.state == .changed, recognizer.byPencil, holder == .finger { takesOver() }
        if recognizer.state == .began { hold(true, pencil: recognizer.byPencil) }
        defer {
            if recognizer.state != .began && recognizer.state != .changed { hold(false, pencil: recognizer.byPencil) }
        }
        switch recognizer.state {
        case .began, .changed:
            if writing == nil, rubbing == nil, let first = recognizer.samples.first {
                begins(at: first.point)
            }
            if rubbing != nil {
                rub(recognizer, lifted: false)
                return
            }
            guard let writing else { return }
            live.show(writing.cut(recognizer.samples + recognizer.predicted), style: writing)
        case .ended:
            if rubbing != nil {
                rub(recognizer, lifted: true)
                return
            }
            written(recognizer.samples)
        case .cancelled where writing != nil && Self.stays(recognizer.samples, byPencil: recognizer.byPencil):
            written(recognizer.samples)
        default:
            // A touch let go (a second finger came) keeps what the eraser took: the page already shows it so. A finger that had only
            // come down was to scroll with the second, and took nothing.
            if rubbing != nil, !recognizer.byPencil, InkSample.isDot(recognizer.samples, within: PolkaStylusMeasure.stroke) { return letGo() }
            if rubbing != nil { rub(recognizer, lifted: true) }
            writing = nil
            live.clear()
        }
    }

    /// A press begins at a point: of the eraser, or a stroke in its look.
    func begins(at point: CGPoint) {
        if rubs() {
            rubbing = 0
        } else {
            writing = style(point)
        }
    }

    /// The stylus came down over its palm's stroke, which wrote or rubbed out as a finger's (InkGesture): that one goes, what it took
    /// comes back, and the stylus's own begins.
    func takesOver() {
        letGo()
        hold(false, pencil: false)
        hold(true, pencil: true)
    }

    /// The stroke being written is none: it leads something on the page (StylusLead) or opens the palette (StylusPalette), and what
    /// it drew or rubbed out goes. The host's `style` and `rubs` give it neither from here on.
    func letGo() {
        if rubbing != nil {
            rubbing = nil
            live.erases(at: nil)
            unrubbed()
        }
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
        let samples = writing.cut(samples)
        live.show(samples, style: writing)
        live.finish()
        ended(samples)
    }

    /// A gesture belongs to one tool (#521 10): while the Pencil writes or rubs out, the music under it stays still
    /// (SheetStill), so a stroke never moves the score: a resting palm is a finger to the pan. A finger writing leaves
    /// the sheet to the second one: its stroke goes and two fingers scroll. The host hears every stroke begin and end, so playback does not move the page under
    /// the pen either. Called by the pen's gesture as a stroke begins and ends (`drew`); sets `holder`.
    func hold(_ on: Bool, pencil: Bool) {
        guard on != down else { return }
        holder = on ? (pencil ? .stylus : .finger) : nil
        if on, pencil {
            sheet.hold()
        } else if !on {
            sheet.letGo()
        }
        penDown(on, pencil)
    }

    /// Hands the eraser's points not handed yet to `rubbed`, and, when it lifts, ends the press.
    private func rub(_ recognizer: InkGesture, lifted: Bool) {
        // Fewer than were handed over: the stylus took the palm's stroke over (InkGesture).
        let gone = rubbing ?? 0
        let points = recognizer.samples.dropFirst(gone > recognizer.samples.count ? 0 : gone).map(\.point)
        rubbing = lifted ? nil : recognizer.samples.count
        live.erases(at: lifted ? nil : recognizer.samples.last?.point, size: recognizer.eraser)
        if !points.isEmpty || lifted { rubbed(points, recognizer.eraser / 2, lifted, recognizer.samples) }
    }

    // MARK: - UIGestureRecognizerDelegate

    /// Nothing writes where the host `refuses` it, nor while it `rests`.
    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard recognizer === gesture, let host else { return true }
        return rules.writes(Self.pointer(touch.type)) && mayBegin(at: touch.location(in: host))
    }

    /// Whether a stroke of a pointer that writes may begin at a point in the host's coordinates.
    func mayBegin(at point: CGPoint) -> Bool { !rests && !refuses(point) }

    /// Two fingers scroll and pinch beside a finger writing, which then lets its stroke go.
    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        other === sheet.pan || other is UIPinchGestureRecognizer
    }
}
