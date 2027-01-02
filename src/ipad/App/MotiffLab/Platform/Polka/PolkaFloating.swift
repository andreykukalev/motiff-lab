import SwiftUI
import UIKit

// What floats over the screen in the kit «Полка»: the popover and the notice.

extension View {
    /// A popover (kit rules, «Компоненты и состояния» and «Области»; canvas B-102): sized by its content on `paper` with the
    /// kit's inner spacing, a `line` frame, corners `radius.xl` and the `popover` shadow, its tip at the control that opened
    /// it (`arrowEdge` is the popover's side the tip is on: `.top` opens it below the control), closed by a touch outside,
    /// a keyboard's Esc or VoiceOver's escape, which reads it as modal. It is drawn by the screen's `polkaPopoverHost`, over everything.
    /// Not `modal` (the place's panel, kit «Лист на пюпитре»: the place's handles in the notes are moved while it is
    /// open), touches outside it go to what is under them and its control closes it.
    /// Without its `tip` it is the list under a piece's title (canvas SP-01).
    func polkaPopover<Content: View>(isPresented: Binding<Bool>, arrowEdge: Edge = .top, modal: Bool = true, tip: Bool = true,
                                     @ViewBuilder content: @escaping () -> Content) -> some View {
        anchorPreference(key: PolkaPopoverKey.self, value: .bounds) { source in
            guard isPresented.wrappedValue else { return nil }
            return PolkaPopoverItem(source: source, edge: arrowEdge, modal: modal, tip: tip, close: { isPresented.wrappedValue = false },
                                    content: AnyView(content()))
        }
    }

    /// Where the popovers opened inside this view are drawn: on the screen's root, so one lies over every other view.
    func polkaPopoverHost() -> some View {
        overlayPreferenceValue(PolkaPopoverKey.self) { item in
            if let item, let source = item.source {
                GeometryReader { proxy in
                    PolkaPopoverLayer(item: item, source: proxy[source], room: proxy.size)
                        .polkaAway(item.away)
                }
            }
        }
    }
}

/// A popover open: where its control is, the side its tip is on, how it closes and what it holds.
struct PolkaPopoverItem {
    /// Nil where no control of the screen opened it: it has no tip then (PolkaReadOnlyHost).
    let source: Anchor<CGRect>?
    let edge: Edge
    var modal = true
    var tip = true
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
/// ramp, in a short window; E-speed-3); its content may read how wide and how high it can be (`polkaPopoverWidth`,
/// `polkaPopoverHeight`). While a field in it is typed in it stands over the keyboard, without its tip where that takes it from its
/// control (E-label-4); one below its control keeps its place and is lower (E-title-3).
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

    private func overKeyboard(_ line: CGFloat) -> CGFloat { Self.foot(line, keyboard: keyboard.map { $0 - start }) }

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
    private var foot: CGFloat { overKeyboard(tipped) }
    private var top: CGFloat { below ? source.maxY + tip.height : foot - size.height }

    /// The most the content may take: the screen's width, and the room on the popover's side of its control, less the
    /// screen's margin and the plate's padding.
    private var fits: CGSize {
        let inset = 2 * PolkaSpace.sm
        let side = below ? overKeyboard(room.height) - source.maxY - tip.height : foot
        return CGSize(width: max(room.width - inset - inset, 0), height: max(side - PolkaSpace.sm - inset, 0))
    }

    private var bubble: some View {
        ScrollView {
            item.content
                .environment(\.polkaPopoverWidth, fits.width)
                .environment(\.polkaPopoverHeight, fits.height)
                .fixedSize()
                .onGeometryChange(for: CGSize.self) { $0.size } action: { content = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: content.width, height: min(content.height, fits.height))
        .padding(PolkaSpace.sm)
        .polkaSurface(.popover)
        // With a menu open over it, Esc is the menu's.
        .background {
            if item.modal, !listOpen { PolkaEscape(close: item.close) }
        }
        .overlay(alignment: below ? .topLeading : .bottomLeading) {
            PolkaPopoverTip(up: below)
                .fill(PolkaSurface.popover.tone)
                .frame(width: tip.width, height: tip.height)
                .offset(x: source.midX - left - tip.width / 2, y: below ? -tip.height : tip.height)
                .opacity(item.tip && item.source != nil && (below || foot == tipped) ? 1 : 0)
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

/// How high it may be before the popover scrolls it: for a content that scrolls a part of itself and keeps the rest in view.
private struct PolkaPopoverHeightKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

extension EnvironmentValues {
    var polkaPopoverWidth: CGFloat? {
        get { self[PolkaPopoverWidthKey.self] }
        set { self[PolkaPopoverWidthKey.self] = newValue }
    }

    var polkaPopoverHeight: CGFloat? {
        get { self[PolkaPopoverHeightKey.self] }
        set { self[PolkaPopoverHeightKey.self] = newValue }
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

/// A message (kit rules, «Сообщение»; canvas NE-20, NE-21; Andrei, 29.12): one line of words and its action («Вернуть»,
/// «Убрать 9.») underlined, with no frame, no shadow and no (i): what matters is in the words, what only explains them is in
/// `spoken`, VoiceOver's words, which also say bars that the line writes in numerals (kit, «Такты числами»), as `actionSpoken`
/// does. It is as high as the piece's line and has paper only under itself; where it stands is the screen's: on that line
/// (PolkaOnLine), on the notes' foot with the panels away (PolkaAwayFoot), on a band at the library's (`polkaMessageBand`). The screen shows it
/// for the kit's 4 s (`shownFor`), or as long as what it tells of lasts. The action's words are never cut (E-notice-1): where one
/// line is too narrow the words wrap, and where they would have less than `wordsLeast` the action goes under them. With
/// `dismiss` it is the app's own remark, which stays until its × (canvas B-01).
struct PolkaNotice: View {
    let text: String
    var spoken: String?
    var action: PolkaAction?
    var actionSpoken: String?
    var dismiss: PolkaAction?
    /// The least width the words wrap to beside the action, grown with the text size: about one long word.
    @ScaledMetric(relativeTo: .body) private var wordsLeast = 2 * PolkaSize.control

    var body: some View {
        Group {
            if let action {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: PolkaMessageMeasure.gap) {
                        words
                        button(action).fixedSize()
                    }
                    HStack(spacing: PolkaMessageMeasure.gap) {
                        words.frame(minWidth: wordsLeast, idealWidth: wordsLeast, alignment: .leading)
                        button(action).fixedSize()
                    }
                    VStack(spacing: 0) {
                        words
                        button(action).fixedSize(horizontal: false, vertical: true)
                    }
                }
            } else {
                HStack(spacing: PolkaMessageMeasure.gap) {
                    words
                    close
                }
            }
        }
        .modifier(PolkaMessagePaper())
        .accessibilityElement(children: .contain)
    }

    private var words: some View {
        Text(text).polkaText(PolkaType.tempoShare.sized(PolkaMessageMeasure.text)).foregroundStyle(PolkaColor.textMuted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, PolkaSpace.xs)
            .accessibilityLabel(spoken ?? text)
    }

    private func button(_ action: PolkaAction) -> some View {
        HStack(spacing: 0) {
            Button(action.title, action: action.perform).buttonStyle(PolkaNoticeActionStyle())
                .accessibilityLabel(actionSpoken ?? action.title)
            close
        }
    }

    /// Its target is higher than the line, which it does not make higher.
    @ViewBuilder private var close: some View {
        if let dismiss { PolkaSmallClose(title: dismiss.title, close: dismiss.perform).frame(height: PolkaSize.stripRest) }
    }

    /// How long a message stays: the kit's 4 s, or nil (until another comes) while VoiceOver or Switch Control runs (kit
    /// rules, «Имена и объявления»).
    static var shownFor: TimeInterval? {
        UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning ? nil : PolkaBehavior.messageDuration
    }
}

/// The paper under a message's words, and no more: as high as the piece's line at least, whose upper rule stays seen. Over the notes' own foot
/// (`polkaMessageOverNotes`) it is a band of the page from side to side, so no line of notes looks out beside the words, and only the words take a touch (canvas BP-08, BP-15).
struct PolkaMessagePaper: ViewModifier {
    @Environment(\.polkaMessageOverNotes) private var overNotes

    func body(content: Content) -> some View {
        if overNotes {
            content
                .padding(.horizontal, PolkaSpace.xl)
                .polkaCatches()
                .frame(maxWidth: .infinity, minHeight: PolkaSize.messageLine)
                .background { PolkaColor.page.allowsHitTesting(false) }
        } else {
            content
                .padding(.horizontal, PolkaSpace.sm)
                .frame(minHeight: PolkaSize.stripRest)
                .background { PolkaColor.paper.padding(.top, PolkaSize.lineWidth) }
                .polkaCatches()
        }
    }
}

private struct PolkaMessageOverNotesKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// A message here lies over the notes, which go on to the screen's foot (PolkaAwayFoot).
    var polkaMessageOverNotes: Bool {
        get { self[PolkaMessageOverNotesKey.self] }
        set { self[PolkaMessageOverNotesKey.self] = newValue }
    }
}

extension View {
    /// A message at the foot of a screen that has no line of a piece (the library): a band of paper from side to side.
    func polkaMessageBand() -> some View {
        padding(.horizontal, PolkaSpace.sm)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.messageLine)
            .background { PolkaColor.paper.ignoresSafeArea(edges: .bottom) }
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

/// A message's action: `ink` words underlined, as high as the piece's line, or higher where a large text takes more lines than
/// one; a finger's touch reaches past it (PolkaPress).
struct PolkaNoticeActionStyle: PolkaPressable {
    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        label
            .polkaText(PolkaType.label.bolder.sized(PolkaMessageMeasure.text))
            .underline()
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaMessageMeasure.actionInset)
            .padding(.vertical, PolkaSpace.xs)
            .frame(minHeight: PolkaSize.stripRest)
            .background(state.pressed ? PolkaColor.track : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.sm)
    }
}
