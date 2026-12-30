import Combine
import UIKit

/// A stroke begun on the sheet right beside a bar's button (#1303): the button takes a finger's touch there too (PolkaPress), so a
/// touch of the stylus in that strip lands on the button, never on the sheet, and was lost. Its own gesture on the window follows
/// each touch of the stylus that lands on something over the sheet, and begins the stroke, from where the touch came down, once a
/// button says that the touch missed it (`PolkaCatchField.missed`). What was hit in earnest never says so and keeps the touch.
@MainActor
final class InkStray: NSObject, UIGestureRecognizerDelegate {
    let gesture = InkGesture()
    /// Whether a stroke may begin at a point of the sheet.
    var writes: (CGPoint) -> Bool = { _ in false }
    private weak var sheet: UIView?
    private var missed: AnyCancellable?

    /// Follows the sheet to the window it is in.
    func follow(_ sheet: UIView) {
        self.sheet = sheet
        gesture.sheet = sheet
        gesture.waits = true
        gesture.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.pencil.rawValue)]
        gesture.delegate = self
        missed = PolkaCatchField.missed.sink { [gesture] in gesture.goOn() }
    }

    /// The sheet is in this window now, or in none.
    func moved(to window: UIWindow?) {
        gesture.view?.removeGestureRecognizer(gesture)
        window?.addGestureRecognizer(gesture)
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let sheet, touch.view?.isDescendant(of: sheet) != true else { return false }
        let at = touch.location(in: sheet)
        return sheet.bounds.contains(at) && writes(at)
    }
}
