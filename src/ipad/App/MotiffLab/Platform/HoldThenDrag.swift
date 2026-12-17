import SwiftUI
import UIKit

/// A finger held on a view and then moved, the kit's «Удержание и ведение»: told as it begins (the hold is long
/// enough), as the finger moves, as it lifts, and when the system takes the gesture away, each with the finger's place
/// in the view's own space. Inside a scroll view a finger that moves before the hold scrolls as ever. From iPadOS 18
/// it is UIKit's own long press (`UILongPressGestureRecognizer` waits for the hold, then follows the finger, and
/// leaves a scroll view's pan alone); on iPadOS 17, where a view takes no UIKit recognizer, SwiftUI's long press
/// followed by a drag. Only the gesture: what it does is the caller's.
enum HoldThenDrag {
    enum Phase: Sendable {
        case began, moved, ended, cancelled
    }
}

extension View {
    /// `act` is called with each phase of a hold and drag on this view.
    @ViewBuilder
    func onHoldThenDrag(_ act: @escaping (HoldThenDrag.Phase, CGPoint) -> Void) -> some View {
        if #available(iOS 18.0, *) {
            gesture(HoldThenDragRecognizer(act: act))
        } else {
            modifier(HoldThenDragSequence(act: act))
        }
    }
}

@available(iOS 18.0, *)
private struct HoldThenDragRecognizer: UIGestureRecognizerRepresentable {
    let act: (HoldThenDrag.Phase, CGPoint) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        UILongPressGestureRecognizer()
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let place = context.converter.localLocation
        switch recognizer.state {
        case .began: act(.began, place)
        case .changed: act(.moved, place)
        case .ended: act(.ended, place)
        case .cancelled, .failed: act(.cancelled, place)
        default: break
        }
    }
}

/// iPadOS 17: SwiftUI's long press, then a drag from where the finger is. The sequence has no cancellation of its
/// own: a drag that never ends is ended by the next hold.
private struct HoldThenDragSequence: ViewModifier {
    let act: (HoldThenDrag.Phase, CGPoint) -> Void
    @State private var began = false

    func body(content: Content) -> some View {
        content.gesture(
            LongPressGesture().sequenced(before: DragGesture(minimumDistance: 0))
                .onChanged { value in
                    guard case .second(true, let drag?) = value else { return }
                    act(began ? .moved : .began, drag.location)
                    began = true
                }
                .onEnded { value in
                    guard began else { return }
                    began = false
                    if case .second(true, let drag?) = value { act(.ended, drag.location) } else { act(.cancelled, .zero) }
                }
        )
    }
}
