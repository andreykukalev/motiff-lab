import Combine
import SwiftUI

// The touch of every button of the kit, in one place (kit rules, «Зоны касания и жесты»; IN-01): on the music stand the arm
// is held out and a finger misses by a little, so in the bars a button takes the touch beside it too.

/// How a button of the kit looks in each state; the touch is PolkaPress's.
protocol PolkaPressable: PrimitiveButtonStyle {
    associatedtype Face: View
    @MainActor @ViewBuilder func face(_ label: PrimitiveButtonStyleConfiguration.Label, _ state: PolkaControlState) -> Face
}

extension PolkaPressable {
    func makeBody(configuration: PrimitiveButtonStyleConfiguration) -> some View {
        PolkaPress(style: self, configuration: configuration)
    }
}

/// A button's touch. In a bar (`polkaCatches`) it takes a finger's touch as far as `touch-catch` beside it, up to the middle
/// between it and the next, and is pressed until the finger is farther than `touch-hold` from its edge; elsewhere, in what
/// scrolls, it is the system's button, and what a finger that slipped or missed a little does is the list's (PolkaListTouch).
/// One that repeats while held (`buttonRepeatBehavior`) stays the system's in a bar too, as only that repeats.
private struct PolkaPress<Style: PolkaPressable>: View {
    let style: Style
    let configuration: PrimitiveButtonStyleConfiguration
    @Environment(\.polkaCatchField) private var field
    @Environment(\.buttonRepeatBehavior) private var repeats
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        if let field, repeats != .enabled {
            PolkaCaughtPress(style: style, configuration: configuration, field: field)
        } else {
            Button(configuration)
                .buttonStyle(PolkaPressFace(style: style, label: configuration.label))
                .polkaListTouch(enabled ? { _ in configuration.trigger() } : nil)
        }
    }
}

/// The system's button in the kit's look, for its place among VoiceOver's elements and the keyboard's; `held` by a touch that
/// is not its own (PolkaCaughtPress).
private struct PolkaPressFace<Style: PolkaPressable>: ButtonStyle {
    let style: Style
    let label: PrimitiveButtonStyleConfiguration.Label
    var held = false

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: held || configuration.isPressed) { state in
            style.face(label, state).contentShape(Rectangle())
        }
    }
}

/// A button in a bar: its touch is its own gesture, taken before the system button's.
private struct PolkaCaughtPress<Style: PolkaPressable>: View {
    let style: Style
    let configuration: PrimitiveButtonStyleConfiguration
    @ObservedObject var field: PolkaCatchField
    @State private var id = UUID()
    /// SwiftUI lets it go also when the touch is taken away, and then nothing is done.
    @GestureState private var held = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.polkaWindowPull) private var window

    var body: some View {
        Button(configuration)
            .buttonStyle(PolkaPressFace(style: style, label: configuration.label, held: held))
            .contentShape(PolkaReach(by: field.reach(of: id)))
            // VoiceOver's frame stays the button's own.
            .contentShape(.accessibility, Rectangle())
            .highPriorityGesture(press(CGRect(origin: .zero, size: field.frames[id]?.size ?? .zero)), including: enabled ? .all : .subviews)
            .modifier(PolkaStands(id: id, field: field))
    }

    private func press(_ face: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($held) { touch, held, _ in held = holds(touch, face) }
            .onChanged { touch in field.came(down: touch.startLocation, face) }
            .onEnded { touch in
                if holds(touch, face) { configuration.trigger() }
            }
    }

    private func holds(_ touch: DragGesture.Value, _ face: CGRect) -> Bool {
        window?.carries != true && PolkaCatchField.holds(touch.location, from: touch.startLocation, face, finger: field.finger)
    }
}

/// Tells a bar's field where a view stands in it.
private struct PolkaStands: ViewModifier {
    let id: UUID
    let field: PolkaCatchField

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(PolkaCatchField.space)) } action: { field.stands(id, at: $0) }
            .onDisappear { field.leaves(id) }
    }
}

/// What is touched in a bar and is no button of the kit (a field, a menu, a switch, what scrolls): the buttons beside it reach
/// to the middle between them.
struct PolkaNeighbour: ViewModifier {
    @Environment(\.polkaCatchField) private var field
    @State private var id = UUID()

    // Out of a bar nothing follows it: a list's rows would tell their places at every step of a scroll.
    @ViewBuilder func body(content: Content) -> some View {
        if let field { content.modifier(PolkaStands(id: id, field: field)) } else { content }
    }
}

/// Where the buttons of one bar stand in it, by which each knows how far its touch goes. The bar's own (`polkaCatches`).
@MainActor
final class PolkaCatchField: ObservableObject {
    nonisolated static let space = "polka-catch"
    /// A touch of the stylus or a pointer landed beside a button and is not the button's: the notes there may have it (InkStray).
    /// Told only by the bars whose buttons' touches reach over the notes themselves.
    static let missed = PassthroughSubject<Void, Never>()
    private let overNotes: Bool

    init(overNotes: Bool = false) { self.overNotes = overNotes }

    @Published private(set) var frames: [UUID: CGRect] = [:]
    /// Whether the last touch to begin is a finger's, which SwiftUI's gestures do not tell.
    private(set) var finger = true

    func began(_ type: UITouch.TouchType) { finger = type == .direct }

    /// A touch of a button came down at `start`, the button's own frame being `face`; tells `missed` of one that is the notes'.
    func came(down start: CGPoint, _ face: CGRect) {
        if overNotes, !finger, !face.contains(start) { Self.missed.send() }
    }

    func stands(_ button: UUID, at frame: CGRect) { frames[button] = frame }

    func leaves(_ button: UUID) { frames[button] = nil }

    func reach(of button: UUID) -> EdgeInsets {
        guard let frame = frames[button] else { return EdgeInsets() }
        return Self.reach(of: frame, among: frames.filter { $0.key != button }.map(\.value))
    }

    /// How far past its own `frame` a button takes a touch on each side: `touch-catch`, or half the way to the button that
    /// stands there, if that is less.
    nonisolated static func reach(of frame: CGRect, among others: [CGRect]) -> EdgeInsets {
        let most = PolkaBehavior.touchCatch
        var reach = EdgeInsets(top: most, leading: most, bottom: most, trailing: most)
        for other in others {
            let across = max(other.minX - frame.maxX, frame.minX - other.maxX)
            let along = max(other.minY - frame.maxY, frame.minY - other.maxY)
            // One laid over the other is no neighbour: whichever lies on top has the touch.
            guard max(across, along) >= 0 else { continue }
            let half = max(across, along) / 2
            switch (across >= along, across >= along ? other.midX > frame.midX : other.midY > frame.midY) {
            case (true, true): reach.trailing = min(reach.trailing, half)
            case (true, false): reach.leading = min(reach.leading, half)
            case (false, true): reach.bottom = min(reach.bottom, half)
            case (false, false): reach.top = min(reach.top, half)
            }
        }
        return reach
    }

    /// Whether a touch at `place` that came down at `start` presses the button whose own frame is `face`: a finger up to
    /// `touch-hold` from its edge, the stylus and a pointer, whose point is exact, only on the button (kit rules, IN-01).
    nonisolated static func holds(_ place: CGPoint, from start: CGPoint, _ face: CGRect, finger: Bool) -> Bool {
        finger ? face.polkaDistance(to: place) <= PolkaBehavior.touchHold : face.contains(start) && face.contains(place)
    }
}

/// A control's place and as far past its sides as it takes a touch.
struct PolkaReach: Shape {
    let by: EdgeInsets

    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX - by.leading, y: rect.minY - by.top,
                    width: by.leading + rect.width + by.trailing, height: by.top + rect.height + by.bottom))
    }
}

extension EdgeInsets {
    /// The piece's line, only as high as its picture, takes a touch over it too: on the page's margin, never on the shelf.
    static let line = EdgeInsets(top: PolkaBehavior.lineCatch, leading: 0, bottom: 0, trailing: 0)
}

/// Gives a bar's buttons their field; a bar within a bar has the outer one's.
private struct PolkaCatches: ViewModifier {
    @StateObject private var field: PolkaCatchField
    @Environment(\.polkaCatchField) private var outer

    init(overNotes: Bool) {
        _field = StateObject(wrappedValue: PolkaCatchField(overNotes: overNotes))
    }

    func body(content: Content) -> some View {
        if outer == nil {
            content.environment(\.polkaCatchField, field).coordinateSpace(.named(PolkaCatchField.space))
                .background(TouchesBegan { [weak field] _, type in field?.began(type) }.accessibilityHidden(true))
        } else {
            content
        }
    }
}

private struct PolkaCatchFieldKey: EnvironmentKey {
    static let defaultValue: PolkaCatchField? = nil
}

extension EnvironmentValues {
    /// The bar the button stands in; nil where it stands in none.
    fileprivate var polkaCatchField: PolkaCatchField? {
        get { self[PolkaCatchFieldKey.self] }
        set { self[PolkaCatchFieldKey.self] = newValue }
    }
}

extension View {
    /// A bar whose buttons take the touches beside them (PolkaPress): the shelf, the top bar, a window's header, a panel's foot, a
    /// notice, what stands over the library's list. What scrolls in it says so (`polkaScrollsInBar`), as a drag there would press.
    /// `overNotes`: what lies beside them is the notes, where the stylus writes; never for a window, whose scrim lies there.
    func polkaCatches(overNotes: Bool = false) -> some View { modifier(PolkaCatches(overNotes: overNotes)) }

    /// What scrolls in a bar: its buttons are a list's, and it stands beside the bar's own.
    func polkaScrollsInBar() -> some View { environment(\.polkaCatchField, nil).modifier(PolkaNeighbour()) }
}
