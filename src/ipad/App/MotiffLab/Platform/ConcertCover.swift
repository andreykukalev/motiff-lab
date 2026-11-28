import SwiftUI
import UIKit

// Concert mode's touches (ADR 0036 section 4, spec score-reading §5, v1.7 e-7): a cover over the pages' view of either view
// (the notes' web view, the PDF's PDFKit view) that takes every touch, so nothing under it selects, writes, zooms or opens
// a mark. Only turning the pages and the way out belong here: what a turn does is the view's (ScoreController.turn,
// PdfController.turn), and whether concert mode is on is PageViewModel's. The keys and pedals stay the pages' view's own
// (PageTurnKey), since the cover never takes the keyboard.

/// The rules of the cover's touches, as plain numbers.
enum ConcertTouch {
    /// Which way a tap at `x` across a cover `width` wide turns: the left half back, the right half forward (spec §5).
    static func turn(at x: CGFloat, width: CGFloat) -> Int {
        x < width / 2 ? -1 : 1
    }

    /// Whether a point is in the top right corner a finger holds to leave (spec §5: a 64 × 64 pt zone).
    static func inCorner(_ point: CGPoint, size: CGSize, zone: CGFloat = CGFloat.ds("concert-corner")) -> Bool {
        point.x >= size.width - zone && point.y <= zone
    }
}

/// The cover as the screens place it over the pages, one element for VoiceOver and Switch Control, whose actions turn the
/// pages and leave (spec §5: «Выйти из концертного режима»); the pages' view under it is hidden from them (E-concert-6).
struct ConcertCover: View {
    /// «По страницам» (a tap or a swipe turns) or «Лентой» (a finger scrolls), as «Вид страницы» says.
    let turning: PageViewSettings.Turning
    /// The pages' own scroll view, which a finger scrolls through the cover in «Лентой».
    let pages: () -> UIScrollView?
    let turn: (Int) -> Void
    /// Gives the pages' view the keyboard, so the keys and pedals turn (ScoreController.focusPage, PdfController.focusPages).
    let focus: () -> Void
    let exit: () -> Void
    let text = UIText.current

    var body: some View {
        ConcertCoverPages(turning: turning, pages: pages, turn: turn, focus: focus, exit: exit)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text["concert.label"])
            .accessibilityHint(text[turning == .pages ? "concert.hint" : "concert.hintScroll"])
            .accessibilityActions {
                if turning == .pages {
                    Button(text["pageView.next"]) { turn(1) }
                    Button(text["pageView.previous"]) { turn(-1) }
                }
                Button(text["concert.exit"], action: exit)
            }
    }
}

private struct ConcertCoverPages: UIViewRepresentable {
    let turning: PageViewSettings.Turning
    let pages: () -> UIScrollView?
    let turn: (Int) -> Void
    let focus: () -> Void
    let exit: () -> Void

    func makeUIView(context: Context) -> ConcertCoverView {
        let view = ConcertCoverView()
        updateUIView(view, context: context)
        return view
    }

    func updateUIView(_ view: ConcertCoverView, context: Context) {
        view.turning = turning
        view.turned = turn
        view.focus = focus
        view.exited = exit
        view.follow(pages())
    }
}

/// The cover itself. «По страницам»: a tap on the left half turns back and on the right half forward, a swipe right or
/// left the same (PageTurnGestures); «Лентой»: a finger scrolls `proxy`, a scroll view of the pages' size that the pages
/// follow, so they scroll as ever and never get the touch. A long press, a pinch and two fingers do nothing. The top
/// right corner (`ConcertTouch.inCorner`) held `--t-concert-hold` shows a circle that fills in `--t-concert-exit`, and then
/// leaves this piece's concert mode; let go earlier or out of the corner, the circle goes and nothing happens (spec §5,
/// answer 7а). A quick tap in the corner is a tap
/// on the right half and turns forward: once the hold begins the tap fails, so a hold never turns (E-concert-3).
final class ConcertCoverView: UIView, UIGestureRecognizerDelegate {
    let proxy = UIScrollView()
    let tap = UITapGestureRecognizer()
    let swipes = PageTurnGestures()
    let hold = UILongPressGestureRecognizer()
    /// The circle that fills while the corner is held, over a disc of the surface so it reads on paper and desk alike.
    let ring = CAShapeLayer()
    private let disc = CAShapeLayer()
    var turning: PageViewSettings.Turning = .pages {
        didSet { proxy.isScrollEnabled = turning == .scroll }
    }

    var turned: (Int) -> Void = { _ in }
    var focus: () -> Void = {}
    var exited: () -> Void = {}
    /// The way out, due once the circle has filled; nil while the corner is not held.
    private(set) var leaving: Task<Void, Never>?
    private weak var pages: UIScrollView?
    private var watching: [NSKeyValueObservation] = []
    /// The two scroll views are being made equal: the change that follows is not the finger's.
    private var mirroring = false
    /// The navigation's swipe back from the left edge, held off while the cover shows, and whether it was on before.
    private weak var back: UIGestureRecognizer?
    private var backWasOn = true

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        proxy.frame = bounds
        proxy.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        proxy.backgroundColor = .clear
        proxy.contentInsetAdjustmentBehavior = .never
        proxy.isScrollEnabled = false
        addSubview(proxy)
        tap.addTarget(self, action: #selector(tapped(_:)))
        tap.delegate = self
        addGestureRecognizer(tap)
        swipes.attach(to: self)
        swipes.swipes = { [weak self] in self?.turning == .pages }
        swipes.turned = { [weak self] by in self?.turned(by) }
        hold.minimumPressDuration = DesignTokens.duration("t-concert-hold")
        hold.addTarget(self, action: #selector(held(_:)))
        hold.delegate = self
        addGestureRecognizer(hold)
        for circle in [disc, ring] {
            circle.isHidden = true
            layer.addSublayer(circle)
        }
        ring.fillColor = UIColor.clear.cgColor
        ring.lineWidth = CGFloat.ds("s-1")
        ring.lineCap = .round
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    /// Follows the pages' own scroll view (the notes' web view's, PDFKit's): `proxy` takes its size, inset and place
    /// (E-concert-4).
    func follow(_ pages: UIScrollView?) {
        guard pages !== self.pages else { return }
        self.pages = pages
        watching = []
        guard let pages else { return }
        // KVO tells on the thread of the change, the main one for a view.
        watching = [
            pages.observe(\.contentSize, options: [.initial, .new]) { [weak self] _, _ in MainActor.assumeIsolated { self?.mirrorPages() } },
            pages.observe(\.contentOffset, options: [.new]) { [weak self] _, _ in MainActor.assumeIsolated { self?.mirrorPages() } },
            proxy.observe(\.contentOffset, options: [.new]) { [weak self] _, _ in MainActor.assumeIsolated { self?.movePages() } },
        ]
    }

    /// The pages' size, inset and place, taken by `proxy`, except while the finger moves it.
    func mirrorPages() {
        guard let pages, !mirroring else { return }
        mirroring = true
        defer { mirroring = false }
        proxy.contentSize = pages.contentSize
        proxy.contentInset = pages.adjustedContentInset
        if !proxy.isTracking && !proxy.isDecelerating { proxy.contentOffset = pages.contentOffset }
    }

    /// The finger scrolled `proxy` in «Лентой»: the pages go with it.
    func movePages() {
        guard let pages, !mirroring, turning == .scroll else { return }
        mirroring = true
        defer { mirroring = false }
        pages.contentOffset = proxy.contentOffset
    }

    /// As the cover comes, once the popover it came from has gone, and at every tap, the pages' view takes the keyboard
    /// again: the keys and pedals turn whatever took it meanwhile (E-concert-2).
    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else {
            swipeBackOn()
            return
        }
        swipeBackOff()
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(DesignTokens.duration("t-slow")))
            self?.focus()
        }
    }

    /// No swipe from the left edge back to the library while the cover shows: the left half only turns back (E-concert-6).
    /// The navigation hides its bar, which already keeps the swipe off; this holds whatever iPadOS does.
    private func swipeBackOff() {
        guard back == nil, let swipe = navigation?.interactivePopGestureRecognizer else { return }
        backWasOn = swipe.isEnabled
        swipe.isEnabled = false
        back = swipe
    }

    private func swipeBackOn() {
        back?.isEnabled = backWasOn
        back = nil
    }

    /// The navigation the screen under the cover is in.
    private var navigation: UINavigationController? {
        var responder = next
        while let at = responder {
            if let controller = at as? UIViewController { return controller as? UINavigationController ?? controller.navigationController }
            responder = at.next
        }
        return nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let zone = CGFloat.ds("concert-corner")
        let radius = CGFloat.ds("h-touch") / 2
        let centre = CGPoint(x: bounds.width - zone / 2, y: zone / 2)
        let circle = UIBezierPath(arcCenter: centre, radius: radius, startAngle: -.pi / 2, endAngle: 3 * .pi / 2, clockwise: true).cgPath
        disc.path = circle
        ring.path = circle
    }

    @objc private func tapped(_ recognizer: UITapGestureRecognizer) {
        focus()
        guard turning == .pages else { return }
        turned(ConcertTouch.turn(at: recognizer.location(in: self).x, width: bounds.width))
    }

    @objc private func held(_ recognizer: UILongPressGestureRecognizer) {
        switch recognizer.state {
        case .began: holdBegan()
        case .changed: holdMoved(to: recognizer.location(in: self))
        case .ended, .cancelled, .failed: holdEnded()
        default: break
        }
    }

    /// The finger held moved: out of the corner the hold is let go, as a release (E-concert-3).
    func holdMoved(to point: CGPoint) {
        guard leaving != nil, !ConcertTouch.inCorner(point, size: bounds.size) else { return }
        holdEnded()
    }

    /// The corner held long enough: the circle shows and fills, and the way out is due once it is full.
    func holdBegan() {
        disc.fillColor = DesignTokens.dynamicColor("surface").resolvedColor(with: traitCollection).cgColor
        disc.strokeColor = DesignTokens.dynamicColor("hairline-strong").resolvedColor(with: traitCollection).cgColor
        ring.strokeColor = DesignTokens.dynamicColor("ink").resolvedColor(with: traitCollection).cgColor
        let filling = CABasicAnimation(keyPath: "strokeEnd")
        filling.fromValue = 0
        filling.toValue = 1
        filling.duration = DesignTokens.duration("t-concert-exit")
        ring.removeAllAnimations()
        ring.add(filling, forKey: "filling")
        disc.isHidden = false
        ring.isHidden = false
        let seconds = filling.duration
        leaving?.cancel()
        leaving = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.holdFilled()
        }
    }

    /// Let go, or the touch taken away (a call, the app sent to the background), before the circle filled: nothing happens.
    func holdEnded() {
        leaving?.cancel()
        leaving = nil
        hideCircle()
    }

    /// The circle full: «Пюпитр» comes back on this piece (`exited`), concert mode still on for the next (decision 36).
    func holdFilled() {
        guard leaving != nil else { return }
        leaving?.cancel()
        leaving = nil
        hideCircle()
        exited()
    }

    private func hideCircle() {
        ring.removeAllAnimations()
        disc.isHidden = true
        ring.isHidden = true
    }

    // MARK: - UIGestureRecognizerDelegate

    /// The hold takes only a finger in the corner.
    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        recognizer !== hold || ConcertTouch.inCorner(touch.location(in: self), size: bounds.size)
    }

    /// A tap turns only while the pages turn; «Лентой» a tap does nothing.
    override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        recognizer !== tap || turning == .pages
    }
}
