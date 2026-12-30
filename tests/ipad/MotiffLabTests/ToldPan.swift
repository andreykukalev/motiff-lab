import UIKit

/// A scroll view's pan in a state of its own.
final class ToldPan: UIPanGestureRecognizer {
    private let told: UIGestureRecognizer.State
    override var state: UIGestureRecognizer.State {
        get { told }
        set {}
    }

    init(_ state: UIGestureRecognizer.State) {
        told = state
        super.init(target: nil, action: nil)
    }
}
