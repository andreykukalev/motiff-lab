import SwiftUI

// A window over the notes (kit rules, «Окно над нотами» and «Панель окном во всю ширину»; IN-05, IN-47…IN-49), pulled down
// by its bar: the notes are seen under it at once, not dimmed; let go below a quarter of the screen it closes, else it
// comes back.

/// The window's bar, 60 high: the grip at the top, what the window has in the middle, and the ×. A finger pulls the window
/// anywhere on it, over its buttons too (PolkaWindowed).
struct PolkaWindowBar<Middle: View>: View {
    let close: PolkaAction
    @ViewBuilder let middle: Middle

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            middle.frame(maxWidth: .infinity)
            PolkaCloseButton(title: close.title, close: close.perform)
        }
        .padding(.horizontal, PolkaSpace.sm)
        .frame(minHeight: PolkaSize.windowBar)
        .overlay(alignment: .top) {
            Capsule().fill(PolkaColor.nodata).frame(width: PolkaBarMeasure.gripWidth, height: PolkaBarMeasure.gripHeight)
                .padding(.top, PolkaSpace.xs)
        }
        .foregroundStyle(PolkaColor.ink)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { PolkaRule(colour: PolkaColor.hair) }
        .polkaCatches()
        .modifier(PolkaPullsWindow(close: close.perform))
    }
}

/// How far a window is pulled down from its place. The window's own (PolkaWindowed); its bar moves it.
@MainActor
final class PolkaWindowPull: ObservableObject {
    @Published private(set) var down: CGFloat = 0
    /// Where on the screen the window's top edge is at rest, and the screen's height.
    private var top: CGFloat = 0
    private var screen: CGFloat = 0
    private var leaving = false

    /// Whether a window let go with its top edge at `edge` of a screen so high closes.
    nonisolated static func closes(at edge: CGFloat, of screen: CGFloat) -> Bool {
        edge > screen * PolkaBehavior.windowClose
    }

    func stands(at top: CGFloat, of screen: CGFloat) {
        self.top = top
        self.screen = screen
    }

    /// The finger went `along` down since the window began to move.
    func follow(_ along: CGFloat) {
        if !leaving { down = max(along, 0) }
    }

    /// Goes the rest of the way down, then `close`s; at once with «Уменьшение движения» (`still`).
    func letGo(still: Bool, close: @escaping () -> Void) {
        guard !leaving, Self.closes(at: top + down, of: screen) else { return }
        leaving = true
        if still { return close() }
        withAnimation(.easeOut(duration: PolkaMotion.panel), completionCriteria: .logicallyComplete) { down = screen } completion: { close() }
    }

    /// The finger is up, or its touch was taken away: a window that is not leaving goes back to its place.
    func comesBack(still: Bool) {
        guard !leaving, down > 0 else { return }
        withAnimation(still ? nil : .easeOut(duration: PolkaMotion.panel)) { down = 0 }
    }

    /// At its place, for the next time it is seen.
    func rest() {
        leaving = false
        down = 0
    }
}

/// The bar's drag, from 10 on, by the finger's way on the screen, for the bar moves with it.
private struct PolkaPullsWindow: ViewModifier {
    let close: () -> Void
    @Environment(\.polkaWindowPull) private var pull
    @Environment(\.accessibilityReduceMotion) private var still
    @GestureState private var held = false

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .simultaneousGesture(drag, including: pull == nil ? .subviews : .all)
            .onChange(of: held) { _, held in if !held { pull?.comesBack(still: still) } }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: PolkaMeasure.dragStart, coordinateSpace: .global)
            .updating($held) { _, held, _ in held = true }
            .onChanged { pull?.follow($0.translation.height - PolkaMeasure.dragStart) }
            .onEnded { _ in pull?.letGo(still: still, close: close) }
    }
}

/// The window's place on the screen and its way down with the finger, over what is seen `under` it; `on` false: a panel at the
/// side or a screen with no window, which does not move and is not cut.
/// While it is `seen` the first swipe from the screen's top is its own, not iPadOS's (`defersSystemGestures`), for its bar
/// starts under the clock.
private struct PolkaWindowed<Under: View>: ViewModifier {
    let on: Bool
    let seen: Bool
    let top: CGFloat
    let screen: CGFloat
    @ViewBuilder let under: () -> Under
    @StateObject private var pull = PolkaWindowPull()

    func body(content: Content) -> some View {
        let corner = pull.down > 0 ? PolkaRadius.xl : 0
        let shape = PolkaWindowShape(corner: corner, beyond: on ? 0 : screen)
        content
            .environment(\.polkaWindowPull, on ? pull : nil)
            .clipShape(shape)
            .background { if pull.down > 0 { shape.fill(PolkaColor.paper).polkaShadow(PolkaShadow.popover.upward) } }
            .offset(y: on ? pull.down : 0)
            .background { if on, pull.down > 0 { under() } }
            .defersSystemGestures(on: on && seen ? .top : [])
            .onChange(of: [top, screen], initial: true) { pull.stands(at: top, of: screen) }
            .onChange(of: seen, initial: true) { pull.rest() }
    }
}

/// The window's edge, with its upper corners rounded while it is pulled down; `beyond` its place where it cuts nothing.
private struct PolkaWindowShape: Shape {
    var corner: CGFloat
    let beyond: CGFloat

    var animatableData: CGFloat {
        get { corner }
        set { corner = newValue }
    }

    func path(in rect: CGRect) -> Path {
        // A plain rectangle at rest: cut by the layer's bounds, with no mask drawn over the scrolling notes.
        guard corner > 0 else { return Path(rect.insetBy(dx: -beyond, dy: -beyond)) }
        return UnevenRoundedRectangle(topLeadingRadius: corner, topTrailingRadius: corner).path(in: rect)
    }
}

private struct PolkaWindowPullKey: EnvironmentKey {
    static let defaultValue: PolkaWindowPull? = nil
}

private extension EnvironmentValues {
    /// The window the bar is of; nil where it is of none that moves.
    var polkaWindowPull: PolkaWindowPull? {
        get { self[PolkaWindowPullKey.self] }
        set { self[PolkaWindowPullKey.self] = newValue }
    }
}

extension View {
    /// A window its bar (PolkaWindowBar) pulls down, with its top edge at `top` of a screen `screen` high, over what is
    /// `under` it where that is not on the screen already (PolkaWindowed).
    func polkaWindow<Under: View>(_ on: Bool, seen: Bool, top: CGFloat, screen: CGFloat,
                                  @ViewBuilder under: @escaping () -> Under) -> some View {
        modifier(PolkaWindowed(on: on, seen: seen, top: top, screen: screen, under: under))
    }
}
