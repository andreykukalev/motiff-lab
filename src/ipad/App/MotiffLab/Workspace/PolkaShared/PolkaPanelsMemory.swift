import SwiftUI

/// How the panels of an open piece were left, whatever closed them, its notes', its PDF's and its recordings' (IN-02): one for a
/// piece, while it is open (`PolkaRemembersPanels`). What a panel shows is its models'; here is only how it stood.
@MainActor
final class PolkaPanelsMemory {
    private var panels: [AnyHashable: (place: Range<Double>?, left: PolkaPanelLeft)] = [:]

    /// How `panel` was left. A panel about a `place` that is another now begins anew, and what it was is forgotten; one `seen` as
    /// the place changes stands as it is.
    func left(_ panel: AnyHashable, at place: Range<Double>? = nil, seen: Bool = false) -> PolkaPanelLeft {
        let kept = panels[panel]
        let left = kept.flatMap { seen || $0.place == place ? $0.left : nil } ?? PolkaPanelLeft()
        panels[panel] = (place, left)
        return left
    }
}

/// How one panel was left.
@MainActor
final class PolkaPanelLeft {
    /// How far it is scrolled, in points from its top. Set to 0 as the panel opens, it is not brought back.
    var scroll: CGFloat = 0
    /// What of it is opened out, by names of its own (`PolkaLeftOpen`).
    var opened: Set<String> = []
    /// What it showed last, for a panel that goes to what is new in it (the assistant's conversation).
    var last: String?

    /// How far a panel can be brought to where it was, `wanted`, with what it holds now in its `room`.
    nonisolated static func reach(_ wanted: CGFloat, content: CGFloat, room: CGFloat) -> CGFloat {
        min(wanted, max(content - room, 0))
    }
}

private struct PolkaPanelsMemoryKey: EnvironmentKey {
    static let defaultValue: PolkaPanelsMemory? = nil
}

private struct PolkaPanelLeftKey: EnvironmentKey {
    static let defaultValue: PolkaPanelLeft? = nil
}

extension EnvironmentValues {
    /// The open piece's; nil where no piece is open.
    var polkaPanelsMemory: PolkaPanelsMemory? {
        get { self[PolkaPanelsMemoryKey.self] }
        set { self[PolkaPanelsMemoryKey.self] = newValue }
    }

    /// The panel's own, given with it (`polkaPanelLeft`); nil: it is not remembered.
    var polkaPanelLeft: PolkaPanelLeft? {
        get { self[PolkaPanelLeftKey.self] }
        set { self[PolkaPanelLeftKey.self] = newValue }
    }
}

/// An open piece remembers its panels until it is closed: one memory for all the screens the piece has.
struct PolkaRemembersPanels: ViewModifier {
    @State private var memory = PolkaPanelsMemory()

    func body(content: Content) -> some View {
        content.environment(\.polkaPanelsMemory, memory)
    }
}

@MainActor
private struct PolkaPanelRemembered: ViewModifier {
    let panel: AnyHashable
    let place: Range<Double>?
    @Environment(\.polkaPanelsMemory) private var memory
    @Environment(\.polkaPanelsAway) private var unseen
    @State private var open = Open()

    func body(content: Content) -> some View {
        content.environment(\.polkaPanelLeft, stood())
    }

    private func stood() -> PolkaPanelLeft? {
        defer { open.panel = panel }
        return memory?.left(panel, at: place, seen: open.panel == panel && !unseen)
    }

    /// The panel drawn last in this place of the screen: the one there now, if it is the same.
    @MainActor
    private final class Open {
        var panel: AnyHashable?
    }
}

extension View {
    /// The view is the open piece's `panel`, about the `place` or about none, and opens as it was left.
    func polkaPanelLeft(_ panel: AnyHashable, at place: Range<Double>? = nil) -> some View {
        modifier(PolkaPanelRemembered(panel: panel, place: place))
    }
}

/// Whether a part of a panel is opened out, by its name in the panel: kept with the panel, else as a view's own state.
@MainActor
@propertyWrapper
struct PolkaLeftOpen: DynamicProperty {
    private let name: String
    @Environment(\.polkaPanelLeft) private var left
    /// What was turned last, and the panel's `left` it was turned in: it says nothing of another.
    @State private var turned: (of: PolkaPanelLeft?, on: Bool)?

    init(_ name: String) { self.name = name }

    var wrappedValue: Bool {
        get {
            if let turned, turned.of === left { return turned.on }
            return left?.opened.contains(name) ?? false
        }
        nonmutating set {
            turned = (left, newValue)
            if newValue { left?.opened.insert(name) } else { left?.opened.remove(name) }
        }
    }

    var projectedValue: Binding<Bool> { Binding(get: { @MainActor in wrappedValue }, set: { @MainActor in wrappedValue = $0 }) }
}

/// Laid under what a panel scrolls: keeps how far it is scrolled and brings it back there as the panel opens. What it holds may
/// come later than the panel, so it goes on until it is there or the panel is scrolled, by a finger or by anything else. A panel
/// left behind the notes whose place changed meanwhile, given another `left`, is at its top again.
struct PolkaPanelScroll: UIViewRepresentable {
    let left: PolkaPanelLeft

    func makeUIView(context: Context) -> Keeper { Keeper(left) }

    func updateUIView(_ keeper: Keeper, context: Context) { keeper.beginAnew(with: left) }

    final class Keeper: UIView {
        private var left: PolkaPanelLeft
        /// Not yet where it was left.
        private var coming = true
        /// Where it was brought last on the way, and what the panel held then.
        private var brought: (offset: CGFloat, content: CGSize)?
        private weak var scroll: UIScrollView?
        private var watches: [NSKeyValueObservation] = []

        init(_ left: PolkaPanelLeft) {
            self.left = left
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil, scroll == nil else { return }
            scroll = sequence(first: self as UIView) { $0.superview }.lazy.compactMap { $0 as? UIScrollView }.first
            // KVO tells on the thread of the change, the main one for a view.
            watches = [
                scroll?.observe(\.contentSize) { [weak self] _, _ in MainActor.assumeIsolated { self?.comeBack() } },
                scroll?.observe(\.contentOffset) { [weak self] _, _ in MainActor.assumeIsolated { self?.moved() } },
            ].compactMap { $0 }
            comeBack()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            comeBack()
        }

        func beginAnew(with now: PolkaPanelLeft) {
            guard now !== left else { return }
            left = now
            coming = false
            if let scroll { scroll.contentOffset.y = -scroll.adjustedContentInset.top }
            moved()
        }

        private func comeBack() {
            coming = coming && left.scroll > 0
            guard coming, let scroll, scroll.bounds.height > 0 else { return }
            let inset = scroll.adjustedContentInset
            let reached = PolkaPanelLeft.reach(left.scroll, content: scroll.contentSize.height + inset.top + inset.bottom, room: scroll.bounds.height)
            brought = (reached - inset.top, scroll.contentSize)
            if scroll.contentOffset.y != reached - inset.top { scroll.contentOffset.y = reached - inset.top }
            if reached == left.scroll { coming = false }
        }

        private func moved() {
            guard let scroll else { return }
            if scroll.isTracking || scroll.isDragging { coming = false }
            // With the same content nothing else moves it than another scroll: VoiceOver's, the keyboard's, the panel's own.
            if let brought, brought.content == scroll.contentSize, abs(brought.offset - scroll.contentOffset.y) > 1 { coming = false }
            if !coming { left.scroll = scroll.contentOffset.y + scroll.adjustedContentInset.top }
        }
    }
}
