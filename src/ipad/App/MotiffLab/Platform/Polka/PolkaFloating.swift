import SwiftUI
import UIKit

// What floats over the screen in the kit «Полка»: the popover and the notice.

extension View {
    /// A popover (kit rules, «Компоненты и состояния» and «Области»; canvas B-102): sized by its content on `paper` with the
    /// kit's inner spacing, a `line` frame, corners `radius.xl` and the `popover` shadow, its tip at the control that opened
    /// it (`arrowEdge` is the popover's side the tip is on: `.top` opens it below the control), closed by a touch outside
    /// or VoiceOver's escape, which reads it as modal. It is drawn by the screen's `polkaPopoverHost`, over everything.
    /// Not `modal` (the place's panel, kit «Лист на пюпитре»: the place's handles in the notes are moved while it is
    /// open), touches outside it go to what is under them and its control closes it.
    func polkaPopover<Content: View>(isPresented: Binding<Bool>, arrowEdge: Edge = .top, modal: Bool = true,
                                     @ViewBuilder content: @escaping () -> Content) -> some View {
        anchorPreference(key: PolkaPopoverKey.self, value: .bounds) { source in
            guard isPresented.wrappedValue else { return nil }
            return PolkaPopoverItem(source: source, edge: arrowEdge, modal: modal, close: { isPresented.wrappedValue = false },
                                    content: AnyView(content()))
        }
    }

    /// Where the popovers opened inside this view are drawn: on the screen's root, so one lies over every other view.
    func polkaPopoverHost() -> some View {
        overlayPreferenceValue(PolkaPopoverKey.self) { item in
            if let item {
                GeometryReader { proxy in
                    PolkaPopoverLayer(item: item, source: proxy[item.source], room: proxy.size)
                        .polkaAway(item.away)
                }
            }
        }
    }
}

/// A popover open: where its control is, the side its tip is on, how it closes and what it holds.
struct PolkaPopoverItem {
    let source: Anchor<CGRect>
    let edge: Edge
    var modal = true
    /// Its control is put away (kit rules, «Скрыть панели»): it goes and is back with it, as it was.
    var away = false
    let close: () -> Void
    let content: AnyView
}

/// The popover open inside a view, for its host; one at a time, the first, but a modal one before the place's panel, which
/// is back as that closes.
struct PolkaPopoverKey: PreferenceKey {
    static var defaultValue: PolkaPopoverItem? { nil }

    static func reduce(value: inout PolkaPopoverItem?, nextValue: () -> PolkaPopoverItem?) {
        let next = nextValue()
        if nextShows(before: value?.modal, next: next?.modal) { value = next }
    }

    /// Whether the next popover shows and not the one before it; each by whether it is modal, nil where there is none.
    static func nextShows(before: Bool?, next: Bool?) -> Bool { before == nil || (before == false && next == true) }
}

/// The popover over the screen: a touch anywhere outside it closes it (a modal one); it stands below its control (above it with its
/// tip at the bottom), within the screen by the kit's small spacing, its tip at the control's middle. Content taller
/// than the room on its side scrolls inside it, so the popover never leaves the screen (the speed's, with the notes'
/// ramp, in a short window; E-speed-3); its content may read how wide it can be (`polkaPopoverWidth`). While a field in it
/// is typed in it stands over the keyboard, without its tip where that takes it from its control (E-label-4).
struct PolkaPopoverLayer: View {
    let item: PolkaPopoverItem
    let source: CGRect
    let room: CGSize
    /// The content's own size, as it lays itself out: the one measure the popover's size and place come from.
    @State private var content = CGSize.zero
    /// The keyboard's top edge at the window's foot, nil while none is there, and where the layer starts in the window.
    @State private var keyboard: CGFloat?
    @State private var start: CGFloat = 0
    /// A list of the content is open over it (PolkaList): VoiceOver reads the list alone.
    @State private var listOpen = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            if item.modal {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: item.close)
                    .accessibilityHidden(true)
            }
            bubble
                .offset(x: left, y: top)
                .accessibilityHidden(listOpen)
        }
        .frame(width: room.width, height: room.height, alignment: .topLeading)
        .onPreferenceChange(PolkaListOpenKey.self) { listOpen = $0 }
        .polkaListHost()
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { start = $0 }
        .onPolkaKeyboard { keyboard = $0 }
    }

    /// The lowest line a popover's plate may reach that would stand down to `line`: over the keyboard by the kit's small
    /// spacing where one is in the way.
    static func foot(_ line: CGFloat, keyboard: CGFloat?) -> CGFloat {
        keyboard.map { min(line, $0 - PolkaSpace.sm) } ?? line
    }

    private var below: Bool { Self.below(item.edge, source: source, height: room.height) }

    /// Whether the popover stands below its control: by its `edge`, but above one at the screen's foot, where under it is not
    /// even a row's height.
    static func below(_ edge: Edge, source: CGRect, height: CGFloat) -> Bool {
        edge != .bottom && (height - source.maxY >= PolkaSize.reach || source.minY < PolkaSize.reach)
    }
    private var tip: CGSize { CGSize(width: PolkaSpace.lg, height: PolkaSpace.sm) }
    /// The plate's size: the content, no taller than its room, and the plate's padding round it.
    private var size: CGSize {
        CGSize(width: content.width + 2 * PolkaSpace.sm, height: min(content.height, fits.height) + 2 * PolkaSpace.sm)
    }
    private var left: CGFloat {
        min(max(source.midX - size.width / 2, PolkaSpace.sm), max(room.width - size.width - PolkaSpace.sm, PolkaSpace.sm))
    }
    /// Where a popover above its control ends by its tip, and where it ends now.
    private var tipped: CGFloat { source.minY - tip.height }
    private var foot: CGFloat { Self.foot(tipped, keyboard: keyboard.map { $0 - start }) }
    private var top: CGFloat { below ? source.maxY + tip.height : foot - size.height }

    /// The most the content may take: the screen's width, and the room on the popover's side of its control, less the
    /// screen's margin and the plate's padding.
    private var fits: CGSize {
        let inset = 2 * PolkaSpace.sm
        let side = below ? room.height - source.maxY - tip.height : foot
        return CGSize(width: max(room.width - inset - inset, 0), height: max(side - PolkaSpace.sm - inset, 0))
    }

    private var bubble: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        return ScrollView {
            item.content
                .environment(\.polkaPopoverWidth, fits.width)
                .fixedSize()
                .onGeometryChange(for: CGSize.self) { $0.size } action: { content = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: content.width, height: min(content.height, fits.height))
        .padding(PolkaSpace.sm)
        // The shadow is the plate's alone: laid on the whole popover, every control in it would cast one too.
        .background { shape.fill(PolkaColor.paper).polkaShadow(PolkaShadow.popover) }
        .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
        .overlay(alignment: below ? .topLeading : .bottomLeading) {
            PolkaPopoverTip(up: below)
                .fill(PolkaColor.paper)
                .frame(width: tip.width, height: tip.height)
                .offset(x: source.midX - left - tip.width / 2, y: below ? -tip.height : tip.height)
                .opacity(below || foot == tipped ? 1 : 0)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(item.modal ? .isModal : [])
        .accessibilityAction(.escape, item.close)
        // Not drawn until its content has laid itself out, so it never shows at no size.
        .opacity(content == .zero ? 0 : 1)
    }
}

/// How wide a popover's content may be on its screen (PolkaPopoverLayer); nil outside a popover.
private struct PolkaPopoverWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    var polkaPopoverWidth: CGFloat? {
        get { self[PolkaPopoverWidthKey.self] }
        set { self[PolkaPopoverWidthKey.self] = newValue }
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

/// A notice (kit rules, «Весь холст в виде «Лист на пюпитре»», 21.12): a light strip of paper in a hairline frame,
/// above the shelf, two to four words and its action («Вернуть», «Отменить») as a button with an outline; no dark plate
/// over the notes. What explains the words (`detail`) is folded into an (i): a touch shows it in a popover under the strip, over
/// the shelf, so the strip neither grows nor moves (Andrei, 25.12; E-notice-2), the pointer's hover names it and VoiceOver reads
/// it with the words (PolkaInfoButton). The screen shows the notice for the kit's 4 s, or until it is
/// closed while VoiceOver or Switch Control runs (`shownFor`), and announces it; `detailToggled` tells it that the (i)
/// was opened or closed, for a screen that keeps the notice while its explanation is read. `spoken` and `actionSpoken`
/// are VoiceOver's words where the notice or its action writes bars in numerals (kit, «Такты числами»). The action's words
/// are never cut (E-notice-1): where one line is too narrow the notice's words wrap, and where they would have less than
/// `wordsLeast` the action goes under them. With `dismiss` it is the app's own remark, which stays until its × (canvas
/// B-01): the frame is the app's dashed line, as round all that the app guesses.
struct PolkaNotice: View {
    let text: String
    var detail: String?
    var spoken: String?
    var action: PolkaAction?
    var actionSpoken: String?
    var dismiss: PolkaAction?
    var detailToggled: (Bool) -> Void = { _ in }
    @State private var detailShown = false
    /// The least width the words wrap to beside the action, grown with the text size: about one long word.
    @ScaledMetric(relativeTo: .body) private var wordsLeast = 2 * PolkaSize.control

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let action {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: PolkaSpace.sm) {
                        words
                        info
                        button(action).fixedSize()
                    }
                    HStack(spacing: PolkaSpace.sm) {
                        words.frame(minWidth: wordsLeast, idealWidth: wordsLeast, alignment: .leading)
                        info
                        button(action).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: PolkaSpace.sm) {
                            words
                            info
                        }
                        button(action).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding([.trailing, .bottom], PolkaSpace.sm)
                }
            } else {
                HStack(spacing: PolkaSpace.sm) {
                    words
                    info
                }
            }
        }
        .padding(.leading, PolkaSpace.md)
        .padding(.trailing, PolkaSpace.xs)
        .frame(minHeight: PolkaSize.control)
        .background(PolkaColor.paper, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        .overlay { edge }
        .accessibilityElement(children: .contain)
        .polkaPopover(isPresented: $detailShown) {
            if let detail { PolkaNoticeDetail(detail: detail) }
        }
        .onChange(of: detailShown) { _, shown in detailToggled(shown) }
    }

    private var words: some View {
        Text(text).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, PolkaSpace.sm)
            .accessibilityLabel(spoken ?? [text, detail].compactMap { $0 }.joined(separator: ". "))
    }

    @ViewBuilder private var info: some View {
        if let detail { PolkaInfoButton(detail: detail, shown: $detailShown) }
    }

    @ViewBuilder private var edge: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        if dismiss == nil {
            shape.strokeBorder(PolkaColor.hair, lineWidth: PolkaSize.lineWidth)
        } else {
            shape.strokeBorder(PolkaColor.app, style: StrokeStyle(lineWidth: PolkaMeasure.controlBorderWidth, lineCap: PolkaSize.guessDashCap,
                                                                  dash: PolkaSize.guessDash))
        }
    }

    private func button(_ action: PolkaAction) -> some View {
        HStack(spacing: 0) {
            Button(action.title, action: action.perform).buttonStyle(PolkaNoticeActionStyle())
                .accessibilityLabel(actionSpoken ?? action.title)
            if let dismiss { PolkaSmallClose(title: dismiss.title, close: dismiss.perform) }
        }
    }

    /// How long a notice stays: the kit's 4 s, or nil (until it is closed) while VoiceOver or Switch Control runs (kit
    /// rules, «Имена и объявления»).
    static var shownFor: TimeInterval? {
        UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning ? nil : PolkaMotion.toast
    }
}

/// The small × of what the app says by itself over or under the notes (canvas B-01): the touch at least 44 pt.
struct PolkaSmallClose: View {
    let title: String
    let close: () -> Void

    var body: some View {
        Button(action: close) {
            PolkaIcon(.x, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
        .accessibilityLabel(title)
        .help(title)
    }
}

/// The notice's action: `ink` words in a `control-border` outline on the paper strip, 44 high, or higher where a large
/// text takes more lines than one.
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
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.xs)
            .frame(minHeight: PolkaSize.touchMin)
            .background(state.pressed ? PolkaColor.surface2 : Color.clear, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) }
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.sm)
    }
}
