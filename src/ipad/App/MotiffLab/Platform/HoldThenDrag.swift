import SwiftUI
import UIKit

/// A finger held on a view and then moved, the kit's «Удержание и ведение»: told as it begins (with the place the
/// finger was held at), as the finger moves, as it lifts, and when the gesture is taken away (the system takes the
/// touch, the app leaves the screen, a scroll view takes it), each with the finger's place in the view's own space.
/// Every `.began` is followed by one `.ended` or one `.cancelled`. Inside a scroll view a finger that moves before the
/// hold scrolls as ever. From iPadOS 18 it is UIKit's own long press (`UILongPressGestureRecognizer` waits for the hold,
/// then follows the finger, and leaves a scroll view's pan alone); on iPadOS 17, where a view takes no UIKit
/// recognizer, SwiftUI's long press followed by a drag (`HoldThenDragSequence`). Only the gesture: what it does is the
/// caller's.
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

/// iPadOS 17: SwiftUI's long press, then a drag. The long press has no place of its own, so the hold is told with the
/// drag's first value, at the place the drag began (`startLocation`: where the finger was held, not where it has moved
/// to since); a hold the finger never moves after is not told, and nothing is owed for it. SwiftUI does not call
/// `onEnded` for a gesture taken away, but it does put a `@GestureState` back: the finger's place going back to nil
/// with no `onEnded` is the cancellation. A view taken off the screen under the finger may tell nothing more, so a caller
/// that keeps something open from `.began` closes it at the next `.began` too.
private struct HoldThenDragSequence: ViewModifier {
    let act: (HoldThenDrag.Phase, CGPoint) -> Void
    /// Where the held finger is; nil with none. SwiftUI puts it back to nil when the gesture ends or is taken away.
    @GestureState private var finger: CGPoint?
    /// `.began` was told, and neither `.ended` nor `.cancelled` yet.
    @State private var told = false

    func body(content: Content) -> some View {
        content
            .gesture(
                LongPressGesture().sequenced(before: DragGesture(minimumDistance: 0))
                    .updating($finger) { value, finger, _ in
                        if case .second(true, let drag?) = value { finger = drag.location }
                    }
                    .onChanged { value in
                        guard case .second(true, let drag?) = value else { return }
                        if !told {
                            told = true
                            act(.began, drag.startLocation)
                        }
                        act(.moved, drag.location)
                    }
                    .onEnded { value in
                        guard told else { return }
                        told = false
                        if case .second(true, let drag?) = value { act(.ended, drag.location) } else { act(.cancelled, .zero) }
                    }
            )
            // After `onEnded`, whichever SwiftUI does first: a lift has told its end by the next turn of the main queue.
            .onChange(of: finger) { _, now in
                guard now == nil else { return }
                DispatchQueue.main.async { tellCancelled() }
            }
    }

    /// The gesture went with no `onEnded`: told as cancelled, once. Changes `told`.
    private func tellCancelled() {
        guard told else { return }
        told = false
        act(.cancelled, .zero)
    }
}
