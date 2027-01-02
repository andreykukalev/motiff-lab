import Combine
import CoreGraphics

// Where the score's page drew what the app follows on it, as its messages report it (`PageEvent`).

/// A playhead's handle as the page reports it (`heads`, Scripts/score/playheads.ts `Grip`): the black line from its top to
/// its bottom, itself its handle (v1.11); the cobalt knob a point, its top and its bottom the same.
struct HeadGrip: Equatable, Sendable {
    var top: CGPoint
    var bottom: CGPoint
}

/// Where the page drew what is followed on it, apart from the controller, so a report draws none of the controller's
/// views again. Only `took` writes them.
@MainActor
final class DrawnPlaces: ObservableObject {
    /// The playheads' handles, in the document's pixels, as the page last reported them (`heads`): InkInput leaves a
    /// finger there to the handle, and VoiceOver's «Курсор звука» follows them.
    @Published private(set) var grips: [HeadGrip] = []
    /// How many times the page has laid its bars out (`laid`): a place read from its `frames` before is an old one.
    @Published private(set) var layouts = 0
    /// Over the falling notes, where the line the musician scrolled to begins, in ticks, while the cursor is out of sight (`fall`).
    @Published private(set) var scrolledTo: Double?
    /// What of the piece the page shows (`sheet`), in ticks.
    let sheet = SheetInView()

    /// Keeps what `event` reports of them. Changes `grips`, `layouts`, `scrolledTo` or `sheet`.
    func took(_ event: PageEvent) {
        switch event {
        case .heads(let spots): grips = spots
        case .laid: layouts += 1
        case .sheet(let shown): sheet.shows(shown)
        case .fall(let tick): scrolledTo = tick
        default: break
        }
    }
}

/// Where the page drew the sign of a labelled place (ticks): its touch target, in the document's pixels.
struct LabelSpot: Equatable, Sendable {
    let place: Range<Double>
    let target: CGRect
}
