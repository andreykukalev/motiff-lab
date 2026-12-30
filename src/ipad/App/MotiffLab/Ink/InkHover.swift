import UIKit

/// The stylus over the glass (behavior.md, 4.11.9, «Наведение»): where the iPad sees it there, the sheet shows where a stroke would
/// begin, in its colour and as thick, or the eraser's ring. It changes nothing.
@MainActor
final class InkHover: NSObject {
    enum Look {
        case stroke(LiveInkView.Style), eraser
    }

    /// What a stroke at a point of the sheet would look like; nil shows nothing there.
    var look: (CGPoint) -> Look? = { _ in nil }
    private weak var live: LiveInkView?

    func attach(to sheet: UIView, drawing live: LiveInkView) {
        self.live = live
        let hover = UIHoverGestureRecognizer(target: self, action: #selector(hovers(_:)))
        hover.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.pencil.rawValue)]
        sheet.addGestureRecognizer(hover)
    }

    @objc private func hovers(_ hover: UIHoverGestureRecognizer) {
        let point = hover.location(in: hover.view)
        let over = hover.state == .began || hover.state == .changed
        live?.hovers(over ? look(point) : nil, at: point)
    }
}
