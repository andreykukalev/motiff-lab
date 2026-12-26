import SwiftUI

/// A TRIAL, never merged (branch claude/v20-touch-probe): how a touch of a row in a scrolling list forgives a finger's slip
/// on the piano's music stand (canvas IN-01). Two ways to try on the iPad, with the limits set there and what came of the
/// last twenty touches (TouchProbeBar).
@MainActor
final class TouchProbe: ObservableObject {
    static let shared = TouchProbe()

    enum Way: String, CaseIterable {
        /// The list goes with the finger at once and comes back; the list itself gives the touch to the row it began on.
        case follows = "А"
        /// The list stands until the finger is past the limit; the rows are plain buttons.
        case stands = "Б"
    }

    /// One touch that began on a row and went no farther than `near`.
    struct Touch {
        let list: String
        /// The farthest the finger was from where it came down.
        let slip: CGFloat
        let speed: CGFloat
        let tap: Bool
        var acted = false
    }

    /// Up to here it is always a tap: iPadOS itself begins to scroll there.
    static let always = PolkaMeasure.dragStart
    /// A touch that went farther was a scroll by intention and is not counted.
    static let near: CGFloat = 60
    static let counted = 20

    @Published var way = Way.follows
    @Published var slop = PolkaBehavior.touchSlop
    /// Points a second: a finger lifted faster turned the list, wherever it was between `always` and `slop`.
    @Published var speed: CGFloat = 300
    @Published private(set) var touches: [Touch] = []

    /// Whether the row of the touch under way, or just lifted, has acted: its button and the list may both give it.
    private var acted = false
    private var underWay = false
    private var number = 0
    /// The touch just lifted, until its button has had the time to act.
    private var lifted: Touch?

    func isTap(slip: CGFloat, speed: CGFloat) -> Bool {
        slip < Self.always || slip < slop && speed < self.speed
    }

    func began() {
        settle()
        number += 1
        acted = false
        underWay = true
    }

    /// A row's action, given by its button or by the list; once for a touch. With no touch (VoiceOver, a keyboard) as is.
    func act(_ action: () -> Void) {
        guard !underWay || !acted else { return }
        acted = true
        action()
    }

    /// The touch is over: what came of it is counted once its button has had the time to act.
    func ended(_ touch: Touch?) {
        lifted = touch
        let mine = number
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            if mine == number { settle() }
        }
    }

    private func settle() {
        underWay = false
        guard var touch = lifted else { return }
        lifted = nil
        guard touch.slip < Self.near else { return }
        touch.acted = acted
        touches = Array((touches + [touch]).suffix(Self.counted))
    }

    func again() { touches = [] }
}

/// A row's button in the trial: the plain one, and its action where the list finds it.
struct ProbeButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Button { TouchProbe.shared.act(action) } label: { label().background(ProbeRow(action: enabled ? action : nil)) }
    }
}

/// Where a row lies in its list and what it does.
private struct ProbeRow: UIViewRepresentable {
    let action: (() -> Void)?

    func makeUIView(context: Context) -> ProbeRowView {
        let view = ProbeRowView()
        view.isUserInteractionEnabled = false
        view.accessibilityElementsHidden = true
        return view
    }

    func updateUIView(_ view: ProbeRowView, context: Context) { view.action = action }
}

final class ProbeRowView: UIView {
    var action: (() -> Void)?
}

extension View {
    /// The scrolling list this content stands in takes part in the trial, under `name`.
    func probeList(_ name: String) -> some View { background(ProbeList(name: name)) }
}

/// Finds the scroll view round the content and listens there.
private struct ProbeList: UIViewRepresentable {
    let name: String

    func makeUIView(context: Context) -> ProbeListView { ProbeListView(name: name) }
    func updateUIView(_ view: ProbeListView, context: Context) {}
}

final class ProbeListView: UIView {
    private let name: String
    private var listener: ProbeListener?

    init(name: String) {
        self.name = name
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("made in code") }

    override func willMove(toWindow window: UIWindow?) {
        super.willMove(toWindow: window)
        guard window == nil else { return }
        listener?.stop()
        listener = nil
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, listener == nil else { return }
        var above = superview
        while let view = above, !(view is UIScrollView) { above = view.superview }
        if let scroll = above as? UIScrollView { listener = ProbeListener(name: name, scroll: scroll) }
    }
}
