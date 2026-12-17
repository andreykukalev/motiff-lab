import SwiftUI
import UIKit

// What floats over the screen in the kit «Полка»: the popover and the notice.

extension View {
    /// A popover (kit rules, «Компоненты и состояния» and «Области»; canvas B-102): sized by its content on `paper` with the
    /// kit's inner spacing, a `line` frame, corners `radius.xl` and the `popover` shadow, its tip at the control that opened
    /// it (`arrowEdge` is the popover's side the tip is on: `.top` opens it below the control), closed by a touch outside
    /// or VoiceOver's escape, which reads it as modal. It is drawn by the screen's `polkaPopoverHost`, over everything.
    func polkaPopover<Content: View>(isPresented: Binding<Bool>, arrowEdge: Edge = .top,
                                     @ViewBuilder content: @escaping () -> Content) -> some View {
        anchorPreference(key: PolkaPopoverKey.self, value: .bounds) { source in
            guard isPresented.wrappedValue else { return nil }
            return PolkaPopoverItem(source: source, edge: arrowEdge, close: { isPresented.wrappedValue = false }, content: AnyView(content()))
        }
    }

    /// Where the popovers opened inside this view are drawn: on the screen's root, so one lies over every other view.
    func polkaPopoverHost() -> some View {
        overlayPreferenceValue(PolkaPopoverKey.self) { item in
            if let item {
                GeometryReader { proxy in
                    PolkaPopoverLayer(item: item, source: proxy[item.source], room: proxy.size)
                }
            }
        }
    }
}

/// A popover open: where its control is, the side its tip is on, how it closes and what it holds.
struct PolkaPopoverItem {
    let source: Anchor<CGRect>
    let edge: Edge
    let close: () -> Void
    let content: AnyView
}

/// The popover open inside a view, for its host; one at a time, the first.
struct PolkaPopoverKey: PreferenceKey {
    static var defaultValue: PolkaPopoverItem? { nil }

    static func reduce(value: inout PolkaPopoverItem?, nextValue: () -> PolkaPopoverItem?) {
        value = value ?? nextValue()
    }
}

/// The popover over the screen: a touch anywhere outside it closes it; it stands below its control (above it with its
/// tip at the bottom), within the screen by the kit's small spacing, its tip at the control's middle.
struct PolkaPopoverLayer: View {
    let item: PolkaPopoverItem
    let source: CGRect
    let room: CGSize
    @State private var size = CGSize.zero

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(perform: item.close)
                .accessibilityHidden(true)
            bubble
                .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
                .offset(x: left, y: top)
        }
        .frame(width: room.width, height: room.height, alignment: .topLeading)
    }

    private var below: Bool { item.edge != .bottom }
    private var tip: CGSize { CGSize(width: PolkaSpace.lg, height: PolkaSpace.sm) }
    private var left: CGFloat {
        min(max(source.midX - size.width / 2, PolkaSpace.sm), max(room.width - size.width - PolkaSpace.sm, PolkaSpace.sm))
    }
    private var top: CGFloat { below ? source.maxY + tip.height : source.minY - tip.height - size.height }

    private var bubble: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        return item.content
            .fixedSize()
            .padding(PolkaSpace.sm)
            // The shadow is the plate's alone: laid on the whole popover, every control in it would cast one too.
            .background { shape.fill(PolkaColor.paper).polkaShadow(PolkaShadow.popover) }
            .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
            .overlay(alignment: below ? .topLeading : .bottomLeading) {
                PolkaPopoverTip(up: below)
                    .fill(PolkaColor.paper)
                    .frame(width: tip.width, height: tip.height)
                    .offset(x: source.midX - left - tip.width / 2, y: below ? -tip.height : tip.height)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape, item.close)
    }
}

/// The popover's tip: a triangle pointing up to its control, or down.
struct PolkaPopoverTip: Shape {
    let up: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: up ? rect.maxY : rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: up ? rect.minY : rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: up ? rect.maxY : rect.minY))
        path.closeSubpath()
        return path
    }
}

/// A notice (kit rules, «Компоненты и состояния»; canvas B-63, B-103): a dark plate above the shelf, over the foot of
/// the notes, `ledge` with `on-ledge` text, as wide as its words up to the room given, and its action («Вернуть»)
/// outlined in brass. The screen shows it for the kit's 4 s, or until it is closed while VoiceOver or Switch Control
/// runs (`shownFor`), and announces it.
struct PolkaNotice: View {
    let text: String
    var action: PolkaAction?

    var body: some View {
        HStack(spacing: PolkaSpace.md) {
            Text(text).polkaText(PolkaType.body).foregroundStyle(PolkaColor.onLedge)
                .fixedSize(horizontal: false, vertical: true)
            if let action {
                Button(action.title, action: action.perform).buttonStyle(PolkaNoticeActionStyle())
            }
        }
        .padding(.leading, PolkaSpace.lg)
        .padding(.trailing, PolkaSpace.sm)
        .padding(.vertical, PolkaSpace.xs)
        .frame(minHeight: PolkaSize.control)
        .background { RoundedRectangle(cornerRadius: PolkaRadius.lg).fill(PolkaColor.ledge).polkaShadow(PolkaShadow.popover) }
        .accessibilityElement(children: .contain)
    }

    /// How long a notice stays: the kit's 4 s, or nil (until it is closed) while VoiceOver or Switch Control runs (kit
    /// rules, «Имена и объявления»).
    static var shownFor: TimeInterval? {
        UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning ? nil : PolkaMotion.toast
    }
}

/// The notice's action: brass words in a brass frame on the dark plate, 44 high.
struct PolkaNoticeActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(state: state) { configuration.label }
        }
    }

    static func look<Label: View>(state: PolkaControlState, @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.sm)
        return label()
            .polkaText(PolkaType.label)
            .foregroundStyle(PolkaColor.brass)
            .padding(.horizontal, PolkaSpace.md)
            .frame(minHeight: PolkaSize.touchMin)
            .background(state.pressed ? PolkaColor.ledge2 : Color.clear, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.brass, lineWidth: PolkaMeasure.controlBorderWidth) }
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.sm)
    }
}
