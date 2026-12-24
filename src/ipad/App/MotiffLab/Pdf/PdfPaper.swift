import PDFKit
import UIKit

/// A touch of a PDF's page as of clean paper (kit rules, «Скрыть панели»; canvas PS-14, PS-15): the app does not know where
/// the notes are on it, so the whole page is paper; and of the clean paper where a panel was (PolkaCleanPaper). A short
/// touch by one finger that moved less than `tap-slop` from where it began; a swipe, a pinch, a drag and a hold are none. UIKit's own tap lets a finger move much farther, so a quick
/// swipe would turn the page and count as a touch too. The stylus's never is (kit rules, «Жесты»; ST-01), nor a pointer's
/// that writes there (with «Only draw with Apple Pencil» the finger's is still the paper's). Recognises beside every other
/// gesture of the view.
@MainActor
final class PdfPaper: NSObject, UIGestureRecognizerDelegate {
    var touched: () -> Void = {}
    /// Whether a touch of the type is the paper's now, not the pen's (PdfController.attachTurns).
    var takes: (UITouch.TouchType) -> Bool = { _ in true }
    private let tap = UITapGestureRecognizer()
    /// Where in the window and when the touch began: the view itself may scroll with the finger.
    private var began: (place: CGPoint, time: TimeInterval) = (.zero, 0)

    /// What the system takes for a hold.
    static let hold = UILongPressGestureRecognizer().minimumPressDuration

    func attach(to view: UIView) {
        tap.addTarget(self, action: #selector(lifted))
        tap.delegate = self
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
    }

    /// Whether a finger that went from one place to another and was down for `seconds` touched the paper.
    static func isTouch(from start: CGPoint, to end: CGPoint, seconds: TimeInterval) -> Bool {
        hypot(end.x - start.x, end.y - start.y) < PolkaBehavior.tapSlop && seconds < hold
    }

    /// Whether a touch of the type is heard at all.
    func hears(_ type: UITouch.TouchType) -> Bool {
        type != .pencil && takes(type)
    }

    @objc private func lifted() {
        let now = ProcessInfo.processInfo.systemUptime
        let end = tap.location(in: nil)
        TouchDiary.note("LIFTED:\(now - began.time)s:\(began.place):\(end)")
        guard Self.isTouch(from: began.place, to: tap.location(in: nil), seconds: now - began.time) else { return }
        touched()
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        began = (touch.location(in: nil), touch.timestamp)
        TouchDiary.note("RECEIVE:\(touch.type.rawValue):\(hears(touch.type))")
        return hears(touch.type)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}

/// The pages as paper: nothing on them but what is printed, and the line between two of them.
extension BarPdfView {
    /// The links of the pages in view go, in memory alone (the PDF is never written back): a touch of a page is a touch of
    /// paper (PdfPaper), so none leaves the app or shows a page the view does not know of (E-pdf-9). As a view is turned
    /// to, before it shows; while the pages scroll, as they come into view.
    func takeLinksOff() {
        guard let document else { return }
        let pages = pagesShown.map { shown in (shown.first...shown.last).compactMap { document.page(at: $0 - 1) } } ?? visiblePages
        for page in pages {
            for link in page.annotations where link.type == "Link" { page.removeAnnotation(link) }
        }
    }

    /// The hair line between two pages side by side, `sm` short of their ends (canvas PS-09, PS-14), on the page's white
    /// that joins them, whatever the theme (PS-17); none with one page. In
    /// PDFKit's document view, as the page ahead is, so it zooms and scrolls with the pages.
    func divide() {
        guard displayMode == .twoUp, let document, let left = document.page(at: first - 1), let right = document.page(at: first),
              let host = documentView else {
            divider.removeFromSuperview()
            return
        }
        let (one, two) = (convert(left.bounds(for: displayBox), from: left), convert(right.bounds(for: displayBox), from: right))
        let top = min(one.minY, two.minY)
        let between = CGRect(x: one.maxX, y: top, width: max(two.minX - one.maxX, 0), height: max(one.maxY, two.maxY) - top)
        let line = CGRect(x: between.midX - PolkaSize.lineWidth / 2, y: top, width: PolkaSize.lineWidth, height: between.height)
        divider.frame = host.convert(between, from: self)
        host.addSubview(divider)
        divider.line.frame = divider.convert(line.insetBy(dx: 0, dy: PolkaSpace.sm), from: self)
    }
}

/// The white between two pages of a PDF side by side, one sheet with them in the dark theme too (PS-17), and the hair line
/// down its middle.
final class PdfDivider: UIView {
    let line = UIView()

    init() {
        super.init(frame: .zero)
        backgroundColor = PolkaPalette.page.light.uiColor
        line.backgroundColor = PolkaPalette.hair.light.uiColor
        addSubview(line)
    }

    required init?(coder: NSCoder) {
        nil
    }
}
