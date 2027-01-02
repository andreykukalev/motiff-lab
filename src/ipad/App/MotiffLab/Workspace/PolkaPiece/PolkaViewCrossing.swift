import UIKit

/// One view of the piece gives way to another (kit rules, «Движение», 30.12; behavior.ru.md, part 10; canvas TL-04): the notes and their PDF,
/// the notes and the whole piece, the notes and the falling ones. The new view is there at once, for the sound and the next touch; over it lies
/// a picture of the screen as it was, which waits for the new view to stand (`arrive`) and fades out in `motion.panel`. The line with the
/// chosen place (`PolkaPlaceSeen`) goes from the former view to where it is in the new one. Asked again half-way, the picture is of what is seen
/// at that moment, so nothing jumps (E-motion-6). With «Уменьшение движения» nothing is laid over. One for the app: it lies over the window.
@MainActor
final class PolkaViewCrossing {
    static let shared = PolkaViewCrossing()
    /// The notes are waited for as long as the motion itself takes, then they are seen coming.
    static let notesPatience: Duration = .seconds(PolkaMotion.panel)
    /// The pages of a PDF and the sheet of a draft, which are read and drawn anew, as long as the longest motion of the notes.
    static let pagesPatience: Duration = .seconds(PolkaMotion.reflow)
    /// The place gone to its new view gives way to the live one from here on.
    private static let settles: CGFloat = 1 / 2

    /// The former view, over the new one until that stands; nil while nothing waits.
    private var waiting: PolkaCrossingSheet?
    /// Where the chosen place was seen in it.
    private var place: Task<PolkaPlaceSeen?, Never>?
    /// What is on its way out.
    private var going: UIView?
    /// Which crossing is the last begun: what those before still wait for is nobody's.
    private var runs = 0

    /// The view in `window` gives way to another next; `place`: where the chosen place is seen in it. Asked again before the new view stood, what
    /// is seen is the former view still. Answers which crossing it is, for `arrive`.
    @discardableResult
    func begin(in window: UIWindow?, patience: Duration = PolkaViewCrossing.notesPatience,
               place: @escaping @MainActor () async -> PolkaPlaceSeen? = { nil }) -> Int {
        runs += 1
        let mine = runs
        if waiting == nil {
            guard let window, !UIAccessibility.isReduceMotionEnabled, let picture = window.snapshotView(afterScreenUpdates: false) else { return mine }
            waiting = PolkaCrossingSheet(picture, over: window)
            // Seen in the picture as it was.
            going?.removeFromSuperview()
            going = nil
            self.place = Task { await place() }
        }
        Task {
            try? await Task.sleep(for: patience)
            if mine == runs { go() }
        }
        return mine
    }

    /// The new view of the crossing `run`, else of the last one, stands: the former one goes, and the place it showed to where `target`
    /// finds it now; nil: the place only fades with the rest.
    func arrive(_ run: Int? = nil, at target: @escaping @MainActor (PolkaPlaceSeen) async -> CGRect? = { _ in nil }) {
        guard waiting != nil, run == nil || run == runs else { return }
        let (mine, place) = (runs, place)
        // Not before the picture is drawn: what has not been seen at its beginning does not go, it jumps.
        let drawn = ContinuousClock.now + PolkaFrameMotion.frame
        Task {
            var way: (from: CGRect, to: CGRect)?
            if let seen = await place?.value, let to = await target(seen) { way = (seen.frame, to) }
            try? await Task.sleep(until: drawn)
            if mine == runs { go(way) }
        }
    }

    private func go(_ way: (from: CGRect, to: CGRect)? = nil) {
        guard let sheet = waiting else { return }
        runs += 1
        (waiting, place, going) = (nil, nil, sheet)
        let animator = PolkaMotion.panelAnimator()
        animator.addAnimations { sheet.picture.alpha = 0 }
        if let way, let line = sheet.window?.resizableSnapshotView(from: way.from, afterScreenUpdates: false, withCapInsets: .zero) {
            line.frame = way.from
            sheet.addSubview(line)
            animator.addAnimations {
                line.center = CGPoint(x: way.to.midX, y: way.to.midY)
                line.transform = CGAffineTransform(scaleX: way.to.width / way.from.width, y: way.to.height / way.from.height)
            }
            animator.addAnimations({ line.alpha = 0 }, delayFactor: Self.settles)
        }
        animator.addCompletion { _ in sheet.removeFromSuperview() }
        animator.startAnimation()
    }

    /// Nothing gives way any more: the screen is seen as it is.
    private func stop() {
        runs += 1
        waiting?.removeFromSuperview()
        going?.removeFromSuperview()
        (waiting, place, going) = (nil, nil, nil)
    }
}

/// The picture of the former view over the window, taking no touch; in a window of another size (the iPad turned) it is of nothing seen there.
private final class PolkaCrossingSheet: UIView {
    let picture: UIView
    private let size: CGSize

    init(_ picture: UIView, over window: UIWindow) {
        (self.picture, size) = (picture, window.bounds.size)
        super.init(frame: window.bounds)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        addSubview(picture)
        window.addSubview(self)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        isHidden = bounds.size != size
    }
}

extension PolkaViewCrossing {
    /// Another source of the piece is on the screen `was` was on (PolkaPieceMaterials): the notes and the PDF's pages show one through the other,
    /// the same line at the same place of the screen (PolkaPdfSameLine). The pages tell themselves that they stand (`PolkaPdfSession`); a recording is no
    /// view of the notes and comes at once.
    func change(from was: PolkaPieceMaterials.Source, to on: PolkaPieceMaterials.Source, in window: UIWindow?) {
        guard was != on else { return }
        guard ![was, on].contains(where: { if case .recording = $0 { true } else { false } }) else { return stop() }
        if on == .pdf {
            begin(in: window, patience: Self.pagesPatience)
        } else if waiting == nil {
            // Else the falling notes are on their way over them, which tell when they stand.
            arrive(begin(in: window))
        }
    }
}

extension PolkaMotion {
    /// `panel` along the kit's curve, for UIKit's views.
    @MainActor
    static func panelAnimator() -> UIViewPropertyAnimator {
        UIViewPropertyAnimator(duration: panel, timingParameters: UICubicTimingParameters(controlPoint1: panelCurve.0, controlPoint2: panelCurve.1))
    }
}
