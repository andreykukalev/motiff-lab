import SwiftUI
import UIKit

/// A finger or the Pencil moved along a view (kit rules, «Запись: отрезок, курсор, скорость», 18.12: «Направление решает
/// первое движение: по горизонтали рисование или курсор, по вертикали прокрутка»): told as it begins, with the place it
/// went down at, as it moves, as it lifts, and when the gesture is taken away (the system takes the touch, the app leaves
/// the screen), each with the place in the view's own space. Every `.began` is followed by one `.ended` or one
/// `.cancelled`. A first movement across (more up or down than to the side, `along`) is not this gesture's: inside a
/// scroll view it scrolls as ever. From iPadOS 18 UIKit's pan, which a scroll view's pan waits for and which fails at
/// once for a movement across; on iPadOS 17, where a view takes no UIKit recognizer, SwiftUI's drag beside the scroll
/// view's (`DragAlongSequence`), which leaves a movement across alone. Only the gesture: what it does is the caller's.
enum DragAlong {
    enum Phase: Sendable {
        case began, moved, ended, cancelled
    }

    /// Whether a first movement goes along the view: more to the side than up or down (E-reccursor-2).
    static func along(_ movement: CGSize) -> Bool {
        abs(movement.width) > abs(movement.height)
    }
}

extension View {
    /// `act` is called with each phase of a finger moved along this view.
    @ViewBuilder
    func onDragAlong(_ act: @escaping (DragAlong.Phase, CGPoint) -> Void) -> some View {
        if #available(iOS 18.0, *) {
            gesture(DragAlongRecognizer(act: act))
        } else {
            modifier(DragAlongSequence(act: act))
        }
    }
}

@available(iOS 18.0, *)
private struct DragAlongRecognizer: UIGestureRecognizerRepresentable {
    let act: (DragAlong.Phase, CGPoint) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        // One finger: two are the wave's pinch, which must not also draw (E-reccursor-13).
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let place = context.converter.localLocation
        switch recognizer.state {
        case .began:
            // The pan begins once the finger has moved: it is told from where the finger went down.
            let moved = recognizer.translation(in: recognizer.view)
            act(.began, CGPoint(x: place.x - moved.x, y: place.y - moved.y))
            act(.moved, place)
        case .changed: act(.moved, place)
        case .ended: act(.ended, place)
        case .cancelled, .failed: act(.cancelled, place)
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        /// A first movement across is the scroll view's: the pan fails.
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let moved = pan.translation(in: pan.view)
            return DragAlong.along(CGSize(width: moved.x, height: moved.y))
        }

        /// A scroll view's pan waits for this one to fail, so a movement along is never taken for a scroll.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other.view is UIScrollView
        }
    }
}

/// iPadOS 17: SwiftUI's drag beside the scroll view's own. Its first change decides: along, the gesture is told from
/// where the finger went down (`startLocation`); across, nothing is told and the scroll view scrolls. SwiftUI does not
/// call `onEnded` for a gesture taken away, but it does put a `@GestureState` back: the finger's place going back to nil
/// with no `onEnded` is the cancellation. A view taken off the screen under the finger may tell nothing more, so a
/// caller that keeps something open from `.began` closes it at the next `.began` too.
private struct DragAlongSequence: ViewModifier {
    let act: (DragAlong.Phase, CGPoint) -> Void
    /// Where the finger is; nil with none. SwiftUI puts it back to nil when the gesture ends or is taken away.
    @GestureState private var finger: CGPoint?
    /// The first change's decision: along (`.began` was told, and neither `.ended` nor `.cancelled` yet), across, or
    /// nil before the first change.
    @State private var decided: Bool?

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(
                DragGesture()
                    .updating($finger) { drag, finger, _ in finger = drag.location }
                    .onChanged { drag in
                        if decided == nil {
                            decided = DragAlong.along(drag.translation)
                            if decided == true { act(.began, drag.startLocation) }
                        }
                        if decided == true { act(.moved, drag.location) }
                    }
                    .onEnded { drag in
                        if decided == true { act(.ended, drag.location) }
                        decided = nil
                    }
            )
            // After `onEnded`, whichever SwiftUI does first: a lift has told its end by the next turn of the main queue.
            .onChange(of: finger) { _, now in
                guard now == nil else { return }
                DispatchQueue.main.async { tellCancelled() }
            }
    }

    /// The gesture went with no `onEnded`: told as cancelled, once. Changes `decided`.
    private func tellCancelled() {
        guard decided != nil else { return }
        if decided == true { act(.cancelled, .zero) }
        decided = nil
    }
}
