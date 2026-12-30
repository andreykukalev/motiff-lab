import SwiftUI

// A window over the notes (kit rules, «Окно над нотами» and «Панель окном во всю ширину»; IN-05, IN-47…IN-49), pulled down
// by its bar: the notes are seen under it at once, not dimmed; let go below a quarter of the screen it closes, else it
// comes back.

/// The window's bar, `height` high: the grip at the top, what the window has in the middle, and the ×. A finger pulls the window
/// anywhere on it, over its buttons too, which it then does not press (`PolkaWindowPull.carries`).
struct PolkaWindowBar<Middle: View>: View {
    let height: CGFloat
    /// A thin rule under it; none where a row under it is part of the same top.
    var ruled = true
    let close: PolkaAction
    @ViewBuilder let middle: Middle

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            middle.frame(maxWidth: .infinity)
            PolkaCloseButton(title: close.title, close: close.perform)
        }
        .padding(.horizontal, PolkaSpace.sm)
        .frame(minHeight: height)
        .overlay(alignment: .top) {
            Capsule().fill(PolkaColor.nodata).frame(width: PolkaBarMeasure.gripWidth, height: PolkaBarMeasure.gripHeight)
                .padding(.top, PolkaSpace.xs)
        }
        .foregroundStyle(PolkaColor.ink)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { if ruled { PolkaRule(colour: PolkaColor.hair) } }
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
    /// Pulled farther than a finger may go from a button, brought back since or not: until the finger is up, one of the bar's that
    /// it came down on, and that goes along under it, is not pressed.
    private(set) var carries = false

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
        guard !leaving else { return }
        down = max(along, 0)
        if down > PolkaBehavior.touchHold - PolkaMeasure.dragStart { carries = true }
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
        carries = false
        guard !leaving, down > 0 else { return }
        withAnimation(still ? nil : .easeOut(duration: PolkaMotion.panel)) { down = 0 }
    }

    /// At its place, for the next time it is seen.
    func rest() {
        leaving = false
        carries = false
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

/// The window's place on the screen and its way down with the finger; `on` false: a panel at the side, which does not move.
/// One that takes the screen from its top edge (`whole`) has no corners at rest, shows what is `under` it as it goes down, and
/// while it is `seen` the first swipe from the screen's top is its own, not iPadOS's, for its bar starts under the clock.
private struct PolkaWindowed<Under: View>: ViewModifier {
    let on: Bool
    let seen: Bool
    let top: CGFloat
    let screen: CGFloat
    let whole: Bool
    @ViewBuilder let under: () -> Under
    @StateObject private var pull = PolkaWindowPull()

    func body(content: Content) -> some View {
        let corner = on && (!whole || pull.down > 0) ? PolkaRadius.xl : 0
        // At rest a whole window is no window for what it holds: nothing of it is cut.
        let shape = PolkaWindowShape(corner: corner, beyond: whole ? screen : 0)
        content
            .environment(\.polkaWindowPull, on ? pull : nil)
            .clipShape(shape)
            .background { if pull.down > 0 { shape.fill(PolkaColor.paper).polkaShadow(PolkaShadow.popover.upward) } }
            .offset(y: on ? pull.down : 0)
            .background { if whole, on, pull.down > 0 { under() } }
            .defersSystemGestures(on: whole && on && seen ? .top : [])
            .onChange(of: [top, screen], initial: true) { pull.stands(at: top, of: screen) }
            // One pulled down and gone stays down while it is carried out of sight; the next time it is seen it is at its place.
            .onChange(of: seen, initial: true) { if seen || !on { pull.rest() } }
    }
}

/// The window's edge with its upper corners rounded; with none, a rectangle that goes `beyond` its place.
private struct PolkaWindowShape: Shape {
    let corner: CGFloat
    let beyond: CGFloat

    func path(in rect: CGRect) -> Path {
        guard corner > 0 else { return Path(rect.insetBy(dx: -beyond, dy: -beyond)) }
        return UnevenRoundedRectangle(topLeadingRadius: corner, topTrailingRadius: corner).path(in: rect)
    }
}

private struct PolkaWindowPullKey: EnvironmentKey {
    static let defaultValue: PolkaWindowPull? = nil
}

extension EnvironmentValues {
    /// The window the bar is of; nil where it is of none that moves.
    var polkaWindowPull: PolkaWindowPull? {
        get { self[PolkaWindowPullKey.self] }
        set { self[PolkaWindowPullKey.self] = newValue }
    }
}

extension View {
    /// A window its bar (PolkaWindowBar) pulls down, with its top edge at `top` of a screen `screen` high (PolkaWindowed).
    func polkaWindow(_ on: Bool = true, seen: Bool = true, top: CGFloat, screen: CGFloat) -> some View {
        modifier(PolkaWindowed(on: on, seen: seen, top: top, screen: screen, whole: false) { EmptyView() })
    }

    /// A window from the screen's `top` down, over what is `under` it (PolkaWindowed).
    func polkaWholeWindow<Under: View>(_ on: Bool, seen: Bool, top: CGFloat, screen: CGFloat, @ViewBuilder under: @escaping () -> Under) -> some View {
        modifier(PolkaWindowed(on: on, seen: seen, top: top, screen: screen, whole: true, under: under))
    }
}
