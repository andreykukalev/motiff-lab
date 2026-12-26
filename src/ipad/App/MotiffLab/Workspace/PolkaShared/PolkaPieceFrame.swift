import SwiftUI

/// The piece screen's one layout (kit rules, «Области» and «Платформа и экран»; canvas B-01, B-62, B-145, P-01, P-02),
/// whatever the piece shows, its notes (PolkaPieceScreen) or its recording (PolkaRecordingScreen): the top bar, the
/// content at the width the panel leaves, the whole-piece strip where there is one, and the shelf; the panel at the content's
/// side however the iPad is held, or, where the notes would keep too little, a window over the top bar and the content
/// (PolkaPiecePanelLayout; IN-47), which keep their size under it, are seen while it is pulled down (PolkaWindow) and are not VoiceOver's. The panel comes from the side in
/// `motion.panel`, the content taking its new width at once. The strip has the room of the thin one (`strip-rest`) and is laid
/// over the screen's foot above the shelf, so the open one grows up over the content, which keeps its size
/// (PolkaStrip). A screen's notice
/// stands there, or over the foot of its content (PolkaPieceOverFoot), laid there by the screen. One layout for both orientations, so the
/// content's view stays the same view through a turn of the iPad. What floats over (the dialogs) stands over the whole
/// screen, which alone ignores the keyboard, so a dialog with a field moves into the room the keyboard leaves and the
/// content keeps its shape. Under another screen of the piece (`covered`: the notes under a recording) it builds the
/// content alone, where it stands. While the panels are away (`away`, PolkaPanelsAway) the top bar, the strip
/// and the shelf stay where they are and are not shown, so the content keeps its place; a touch of the clean paper there
/// brings them back. An open panel is kept as it is, unseen, and the content has its room too: the size it has with no
/// panel open (BP-02; Andrei, 24 December). The page being white in both themes, the whole screen is white then, as it is
/// in sight-reading, and what is still seen there lies on the page (`onPage`; BP-10); beside a content that is no page at
/// that end, the lanes or two places side by side, it follows the theme as they do (`PolkaThemedEnds`).
/// A content that is all paper, a PDF's pages, takes the whole screen meanwhile (`fills`; PS-14).
/// While a window stands over the notes (`behind`; «Падающие ноты», IN-05) the top bar's place is its bar, a little higher,
/// and the content is pulled down with it over the notes as they were, a side panel, the strip and the shelf staying.
/// It only places: every state is its slots' owners'.
struct PolkaPieceFrame<Header: View, Content: View, Panel: View, Strip: View, Shelf: View, Over: View>: View {
    /// Only the content shows, with nothing around it (sight-reading, B-27).
    let bare: Bool
    /// Another screen of the piece stands over this one (a recording's over the notes'): only the content is built, in
    /// the place and at the size it has with everything around it, so its view stays the same view and nothing that is
    /// covered is there for VoiceOver, a keyboard or a switch to reach. Hiding them from accessibility left them in
    /// the tree the UI tests read (walk runs 50052373296 and 50058577721).
    let covered: Bool
    let panelOpen: Bool
    /// The open panel is behind the content the musician went back to from its window: kept as it is and unseen, so it
    /// comes back at the same place.
    let panelBehind: Bool
    /// Takes a panel's window away from what it covers (`EnvironmentValues.polkaPanelLeave`); nil with no panel.
    let leave: (() -> Void)?
    let hasStrip: Bool
    /// The top bar, the strip, the shelf and the open panel, a popover of the shelf too, are put away.
    let away: Bool
    /// While the panels are away the content takes the whole screen, under the system's bars too, and every touch is its
    /// own: a PDF's pages.
    let fills: Bool
    /// What it leaves free of the whole screen then, at the top under the system's bar and at the foot: what stands there lies
    /// on none of it (sight-reading's slider and numbers).
    let clear: EdgeInsets
    let bringBack: () -> Void
    /// The notes behind the window the header and the content are; nil: they are no window.
    let behind: PolkaNotesBehind?
    /// The screen's shape as laid out, first and after each turn of the iPad.
    let turned: (_ landscape: Bool) -> Void
    let header: (_ landscape: Bool) -> Header
    /// The content, given the layout and whether a panel stands beside it now.
    let content: (_ layout: PolkaPiecePanelLayout, _ beside: Bool) -> Content
    let panel: (PolkaPiecePanelLayout) -> Panel
    let strip: () -> Strip
    let shelf: () -> Shelf
    let over: () -> Over
    /// The shelf's height as it lays itself out: one row, or more where its groups do not fit one (PolkaShelfLayout).
    @State private var shelfHeight = PolkaSize.shelf
    /// The ends of the screen where the content is no page of notes now.
    @State private var themed: VerticalEdge.Set = []
    @Environment(\.accessibilityReduceMotion) private var still

    init(bare: Bool = false, covered: Bool = false, panelOpen: Bool = false, panelBehind: Bool = false,
         leave: (() -> Void)? = nil, hasStrip: Bool = false, away: Bool = false, fills: Bool = false, clear: EdgeInsets = EdgeInsets(),
         bringBack: @escaping () -> Void = {}, behind: PolkaNotesBehind? = nil,
         turned: @escaping (_ landscape: Bool) -> Void = { _ in },
         @ViewBuilder header: @escaping (_ landscape: Bool) -> Header,
         @ViewBuilder content: @escaping (_ layout: PolkaPiecePanelLayout, _ beside: Bool) -> Content,
         @ViewBuilder panel: @escaping (PolkaPiecePanelLayout) -> Panel,
         @ViewBuilder strip: @escaping () -> Strip,
         @ViewBuilder shelf: @escaping () -> Shelf,
         @ViewBuilder over: @escaping () -> Over) {
        self.bare = bare
        self.covered = covered
        self.panelOpen = panelOpen
        self.panelBehind = panelBehind
        self.leave = leave
        self.hasStrip = hasStrip
        self.away = away
        self.fills = fills
        self.clear = clear
        self.bringBack = bringBack
        self.behind = behind
        self.turned = turned
        self.header = header
        self.content = content
        self.panel = panel
        self.strip = strip
        self.shelf = shelf
        self.over = over
    }

    var body: some View {
        ZStack {
            screen.ignoresSafeArea(.keyboard)
                .onPreferenceChange(PolkaThemedEnds.self) { themed = $0 }
                .transformPreference(PolkaPopoverKey.self) { $0?.away = away }
            if !covered { over().polkaOnPage(onPage(.bottom)) }
        }
        .polkaPopoverHost()
        .animation(still ? nil : .easeInOut(duration: PolkaMotion.panels), value: away)
        .statusBarHidden(filled)
        .polkaStatusBarOnPage(onPage(.top) && !covered)
        .persistentSystemOverlays(filled ? .hidden : .automatic)
    }

    /// The content takes the whole screen now.
    private var filled: Bool { fills && away }

    /// Where the panels were at this end of the screen is the notes' page now.
    private func onPage(_ end: VerticalEdge) -> Bool { !fills && (away || bare) && !themed.contains(VerticalEdge.Set(end)) }

    /// How high the bar over the content is.
    private var bar: CGFloat { behind == nil ? PolkaSize.topbar : PolkaSize.windowBar }

    private func ground(_ end: VerticalEdge) -> Color { onPage(end) ? PolkaColor.page : PolkaColor.paper }

    /// How far the content goes past its place on every side to take the whole screen, but what it leaves `clear`.
    private func beyond(_ safe: EdgeInsets) -> EdgeInsets {
        guard filled else { return EdgeInsets() }
        return EdgeInsets(top: (clear.top > 0 ? clear.top : -safe.top) - PolkaSize.topbar, leading: -safe.leading,
                          bottom: clear.bottom - (shelfHeight + (hasStrip ? PolkaSize.stripRest : 0) + safe.bottom), trailing: -safe.trailing)
    }

    /// The top bar, the content with the panel, the strip and the shelf.
    private var screen: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width > proxy.size.height
            let around = bar + (hasStrip ? PolkaSize.stripRest : 0) + shelfHeight
            let room = CGSize(width: proxy.size.width, height: max(proxy.size.height - (bare ? 0 : around), 0))
            let layout = PolkaPiecePanelLayout(room: room, landscape: wide, density: ScreenDensity.now)
            let open = panelOpen && !bare, seen = open && !panelBehind
            let window = layout.covers(panel: seen)
            let alone = bare || covered
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    if !alone {
                        header(wide).environment(\.polkaPanelsAway, away).polkaOnPage(onPage(.top)).overlay { paper }.accessibilityHidden(window && !away)
                            // Its buttons take a touch a little under them (PolkaPress), before the content.
                            .zIndex(away ? 0 : 1)
                    }
                    // Covered, it is not laid out again for panels that go and come over what covers it.
                    let beside = seen && (covered || !away) && !window
                    content(layout, beside)
                        .padding(filled ? beyond(proxy.safeAreaInsets) : beside ? layout.notesInset : EdgeInsets())
                        // At its new size at once: the pages are fitted anew at every size they are given.
                        .transaction(value: away) { $0.animation = nil }
                        .accessibilityHidden(window && !covered && !away)
                        .frame(height: room.height)
                        .modifier(PolkaContentEdge(clips: !fills))
                }
                .modifier(PolkaWindowOverNotes(behind: behind, seen: !away && !covered, on: proxy))
                // Here in the tree, so VoiceOver reads the panel after the notes and before the strip and the shelf (the kit's order).
                .overlay(alignment: .topTrailing) { comes(open && !covered, layout, on: proxy) }
                if !alone {
                    if hasStrip { Color.clear.frame(height: PolkaSize.stripRest) }
                    shelf()
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { shelfHeight = $0 }
                        .polkaAway(away)
                }
            }
            .overlay(alignment: .bottom) {
                if !alone { paper.frame(height: shelfHeight + (hasStrip ? PolkaSize.stripRest : 0)) }
            }
            // Told that it is away too: a notice on its line is the clean paper's then (PolkaPieceLine).
            .overlay(alignment: .bottom) {
                if hasStrip, !alone { strip().environment(\.polkaPanelsAway, away).polkaAway(away).padding(.bottom, shelfHeight) }
            }
            // Covered, the content stays under the top bar's place, which is not built.
            .padding(.top, covered && !bare ? bar : 0)
            .onChange(of: wide, initial: true) { _, now in turned(now) }
        }
        // The content lies over where the two meet.
        .background { VStack(spacing: 0) { ground(.top); ground(.bottom) }.ignoresSafeArea() }
    }

    /// The open panel in its place, at the side under the top bar or from the screen's top in a window, and how it comes and
    /// goes. The same view in both places, so a turn of the iPad keeps all it holds.
    private func comes(_ open: Bool, _ layout: PolkaPiecePanelLayout, on screen: GeometryProxy) -> some View {
        let unseen = away || panelBehind, window = layout.side == nil, safe = screen.safeAreaInsets
        return ZStack {
            if open {
                panel(layout)
                    .environment(\.polkaPanelLeave, window ? leave : nil)
                    .environment(\.polkaPanelsAway, unseen)
                    .frame(width: layout.side ?? layout.room.width, height: layout.room.height + (window ? bar : 0))
                    .polkaWindow(window, seen: !unseen, top: safe.top, screen: safe.top + screen.size.height + safe.bottom) { EmptyView() }
                    .padding(.top, window ? 0 : bar)
                    .polkaAway(unseen)
                    .transition(still ? .opacity : .move(edge: .trailing))
            }
        }
        .animation(.easeInOut(duration: PolkaMotion.panel), value: open)
    }

    /// The clean paper over a place whose panel is away.
    @ViewBuilder private var paper: some View {
        if away, !fills { PolkaCleanPaper(touched: bringBack) }
    }
}

/// Cuts a content at its place, but one that can go past it (`PolkaPieceFrame.fills`).
private struct PolkaContentEdge: ViewModifier {
    let clips: Bool

    func body(content: Content) -> some View {
        if clips { content.clipped() } else { content }
    }
}

/// What stands at the foot of a piece screen's content, above the shelf and never on it, whose controls stay in reach
/// (kit rules, «Весь холст в виде «Лист на пюпитре»»: the light notices): one under another from the content's lower
/// left corner, the kit's `md` from its side and `sm` from its foot. The recording lays it over its wave, a PDF that is
/// not here over its words; what is told over notes stands on the line under them (PolkaPieceLine).
struct PolkaPieceOverFoot<Content: View>: View {
    /// How far over the foot they stand: over the open strip, which lies on the content's foot.
    var lift: CGFloat = 0
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            Spacer(minLength: 0)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PolkaSpace.md)
        .padding(.bottom, PolkaSpace.sm + lift)
    }
}

/// A session's notice as a piece screen shows it (kit rules, «Уведомление»), the notes' or the recording's: the words,
/// and the way back when the notice has one, by the name it gives («Убрать 9.») or «Вернуть», else what the screen
/// offers with it (`offer`: a name for the mark a recording's notice tells of).
struct PolkaPieceTold: View {
    let notice: PolkaSessionNotice
    let text: UIText
    let bringBack: () -> Void
    var offer: PolkaAction?
    /// The notice's (i) opened or closed, for the session to keep the notice while it is read (PolkaNoticeWait).
    let read: (_ read: Bool, _ id: UUID) -> Void

    var body: some View {
        PolkaNotice(text: notice.text, detail: notice.detail, spoken: notice.spoken,
                    action: notice.bringsBack ? PolkaAction(title: notice.backTitle ?? text["polkaPiece.bringBack"], perform: bringBack) : offer,
                    actionSpoken: notice.bringsBack ? notice.backSpoken : nil, detailToggled: { read($0, notice.id) })
            .id(notice.id)
    }
}
