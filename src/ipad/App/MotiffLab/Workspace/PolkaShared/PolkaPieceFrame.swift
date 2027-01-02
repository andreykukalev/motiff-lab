import SwiftUI

/// The piece screen's one layout (kit rules, «Области» and «Платформа и экран»; canvas B-01, B-62, B-145, P-01, P-02),
/// whatever the piece shows, its notes (PolkaPieceScreen) or its recording (PolkaRecordingScreen): the top bar, the
/// content at the width the panel leaves, the piece's map where there is one, and the shelf; the panel at the content's
/// side however the iPad is held, or, where the notes would keep too little, a window over the content
/// (PolkaPiecePanelLayout; IN-47), which keeps its size under it, is seen while it is pulled down (PolkaWindow) and is not VoiceOver's; the top bar
/// with «Библиотека» and the shelf stay in view (IN-03). The panel comes from the side, the window from the foot, the bars go over the
/// screen's edges, and the content goes to its new place as one page, all in one motion (PolkaFrameMotion). The strip has the room of the thin one (`strip-rest`) and is laid
/// over the screen's foot above the shelf, so the open one grows up over the content, which keeps its size
/// (PolkaMap). A screen's notice
/// stands on that line, laid there by the screen (PolkaOnLine). One layout for both orientations, so the
/// content's view stays the same view through a turn of the iPad. What floats over (the dialogs) stands over the whole
/// screen, which alone ignores the keyboard, so a dialog with a field moves into the room the keyboard leaves and the
/// content keeps its shape. Under another screen of the piece (`covered`: the notes under a recording) it builds the
/// content alone, where it stands. While the panels are away (`away`, PolkaPanelsAway) the top bar, the strip
/// and the shelf are out of sight, and a page of notes (`notes`) has their places too, from the top bar's to the foot (`Room.tall`; BP-02, BP-11);
/// another sheet of notes (`grows`: the whole piece, a draft, two places side by side; BP-04, BP-07, BP-13) stays where it was and has what was under it; whatever else
/// is the content stays as it was. A touch of the clean paper in a place no content has brings them back. An open panel is kept as it is, unseen, and the content has its room too: the size it has with no
/// panel open (BP-02; Andrei, 24 December). The page being white in both themes, the whole screen is white then, as it is
/// in sight-reading, and what is still seen there lies on the page (`onPage`; BP-10); beside a content that is no page at
/// that end, the lanes or two places side by side, it follows the theme as they do (`PolkaThemedEnds`).
/// A content that is all paper, a PDF's pages, takes the whole screen meanwhile (`fills`; PS-14).
/// What stands at the foot of the content (`foot`; «Падающие ноты», IN-05), over the piece's line, takes its room from the content, which goes
/// to its new one in the same motion; the top bar, the strip and the shelf stay. It and a panel never stand together (PolkaFootOrPanel).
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
    /// The page of notes the content is; nil: something else, which goes to its new width without its lines followed.
    let notes: PolkaCarriedNotes?
    /// No page of notes, but a sheet whose own paper goes on to the foot while the panels are away.
    let grows: Bool
    /// While the panels are away the content takes the whole screen, under the system's bars too, and every touch is its
    /// own: a PDF's pages.
    let fills: Bool
    /// What it leaves free of the whole screen then, at the top under the system's bar and at the foot: what stands there lies
    /// on none of it (sight-reading's slider and numbers).
    let clear: EdgeInsets
    let bringBack: () -> Void
    /// What stands at the notes' top right corner, while a panel's window lies over them at its foot; the notes stand lower by its height. Nil: no room is kept.
    let plaque: PolkaFramePlaque?
    /// What stands at the content's foot; nil: nothing, and the content has its whole room.
    let foot: PolkaFrameFoot?
    /// What the tool in hand lays over the notes' foot (PolkaFootPanel, PolkaFootSigns): over the map and, with the panels away, at the sheet's foot,
    /// where it goes with them; whether it is seen there is its own. Nil: nothing.
    let hand: AnyView?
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
    /// The strip's height as it lays itself out: the map's, or more with the pencil's panel over it.
    @State private var stripHeight = PolkaSize.strip
    @StateObject private var motion = PolkaFrameMotion()
    /// The panel and what stands at the foot as they were built last, which go away after they are closed.
    @State private var last = PolkaLastPanel<Panel>()
    @State private var lastFoot = PolkaLastPanel<PolkaFrameFoot>()
    @Environment(\.accessibilityReduceMotion) private var still

    init(bare: Bool = false, covered: Bool = false, panelOpen: Bool = false, panelBehind: Bool = false,
         leave: (() -> Void)? = nil, hasStrip: Bool = false, away: Bool = false, notes: PolkaCarriedNotes? = nil, grows: Bool = false, fills: Bool = false, clear: EdgeInsets = EdgeInsets(),
         bringBack: @escaping () -> Void = {}, plaque: PolkaFramePlaque? = nil, foot: PolkaFrameFoot? = nil, hand: AnyView? = nil,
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
        self.notes = notes
        self.grows = grows
        self.fills = fills
        self.clear = clear
        self.bringBack = bringBack
        self.plaque = plaque
        self.foot = foot
        self.hand = hand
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
            if !covered { over().polkaOnPage(onPage(.bottom)).animation(still ? nil : PolkaMotion.panelMove, value: away) }
        }
        .polkaPopoverHost()
        .statusBarHidden(filled)
        .polkaStatusBarOnPage(onPage(.top) && !covered)
        .persistentSystemOverlays(filled ? .hidden : .automatic)
    }

    /// The content takes the whole screen now.
    private var filled: Bool { fills && away }

    /// Where the panels were at this end of the screen is the notes' page now.
    private func onPage(_ end: VerticalEdge) -> Bool { !fills && (away || bare) && !themed.contains(VerticalEdge.Set(end)) }

    /// The top bar, the content with the panel, the strip and the shelf.
    private var screen: some View {
        GeometryReader { proxy in
            let stand = stand(on: proxy)
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    if !stand.alone { top(stand) }
                    PolkaCarriedContent(motion: motion, room: stand.layout.room, safeTop: stand.safe.top, ground: notes == nil || fills ? .clear : PolkaColor.page,
                                        content: content(stand.layout, stand.laid.beside).padding(insets(stand.laid, stand)).polkaHeld(held?.notes)
                                            .accessibilityHidden(stand.window && !covered && !away))
                        .modifier(PolkaContentEdge(clips: !fills, past: stand.shown.room.tall ? tallBy : 0))
                        .offset(y: -stand.raised)
                }
                // Here in the tree, so VoiceOver reads the panel after the notes and before the strip and the shelf (the kit's order).
                .overlay(alignment: .bottom) { rises(stand) }
                .overlay(alignment: .topTrailing) { comes(stand) }
                if !stand.alone { bottom(stand) }
            }
            .overlay(alignment: .bottom) {
                if !stand.alone, !grows { paper.frame(height: shelfHeight + stripRest) }
            }
            // Told that it is away too: a notice on its line is the clean paper's then (PolkaPieceLine).
            .overlay(alignment: .bottom) {
                if hasStrip, !stand.alone {
                    strip().environment(\.polkaPanelsAway, away).polkaAway(away, slides: true)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { stripHeight = $0 }
                        .padding(.bottom, shelfHeight)
                        .offset(y: stand.sunk)
                }
            }
            .overlay(alignment: .bottom) {
                if let hand, !stand.alone {
                    hand.environment(\.polkaPanelsAway, away)
                        .padding(.bottom, shelfHeight + stripRest)
                        .offset(y: stand.shown.bars ? 0 : shelfHeight + stripRest)
                }
            }
            .overlay(alignment: stand.window && !away ? .bottomTrailing : .topTrailing) { if !stand.alone { plaque(stand) } }
            // Covered, the content stays under the top bar's place, which is not built.
            .padding(.top, covered && !bare ? PolkaSize.topbar : 0)
            // The content lies over where the two meet.
            .background { VStack(spacing: 0) { ground(.top, stand); ground(.bottom, stand) }.ignoresSafeArea() }
            .onChange(of: stand.layout.landscape, initial: true) { _, now in turned(now) }
            .onChange(of: Wanted(shape: stand.wanted, width: proxy.size.width, height: stand.layout.room.height, alone: stand.alone, held: held?.height), initial: true) { was, now in
                goes(from: was, to: now, stand)
            }
        }
    }

    /// Where everything stands now, and is to stand.
    private struct Stand {
        let layout: PolkaPiecePanelLayout
        let safe: EdgeInsets
        /// Only the content is built.
        let alone: Bool
        /// The panel lies over the content.
        let window: Bool
        let wanted: PolkaFrameMotion.Shape
        /// What is seen, on its way to what is `wanted`, and the room the content is laid out in.
        let shown: PolkaFrameMotion.Shape
        let laid: PolkaFrameMotion.Room
        /// How far the notes are up in the top bar's place.
        let raised: CGFloat
        /// How far the piece's line, opened too, and the shelf go to be out of sight.
        let sunk: CGFloat
        /// The whole screen's height: past it nothing is seen.
        let foot: CGFloat
    }

    private struct Wanted: Equatable {
        let shape: PolkaFrameMotion.Shape
        let width: CGFloat
        /// The content's whole room.
        let height: CGFloat
        let alone: Bool
        /// How high the finger holds what stands at the foot.
        let held: CGFloat?
    }

    private var stripRest: CGFloat { hasStrip ? PolkaSize.stripRest : 0 }
    /// What the top bar, the piece's line and the shelf take of the screen.
    private var barsRoom: CGFloat { PolkaSize.topbar + stripRest + shelfHeight }
    /// How far a page of notes goes up with the panels away: into the top bar's place. Another sheet stays.
    private var rise: CGFloat { notes == nil ? 0 : PolkaSize.topbar }
    /// What the content's room is higher by then.
    private var tallBy: CGFloat { rise + stripRest + shelfHeight }
    private var alone: Bool { bare || covered }
    /// What stands at the foot under the finger; put away or covered, it is let go.
    private var held: PolkaFrameFoot.Held? { away || alone ? nil : foot?.held }

    private func stand(on proxy: GeometryProxy) -> Stand {
        let size = proxy.size, safe = proxy.safeAreaInsets
        let height = bare ? size.height : size.height - barsRoom
        let layout = PolkaPiecePanelLayout(room: CGSize(width: size.width, height: max(height, 0)), landscape: size.width > size.height,
                                           density: ScreenDensity.now)
        let seen = panelOpen && !bare && !panelBehind
        let window = layout.covers(panel: seen)
        let footHeight = foot?.takes(of: layout.room, held: held) ?? 0
        // Covered, it is not laid out again for panels that go and come over what covers it.
        let room = PolkaFrameMotion.Room(beside: seen && (covered || !away) && !window, filled: filled, tall: (notes != nil || grows) && !fills && !alone && away,
                                         lowered: plaque != nil && !alone && (away || !window) ? PolkaFramePlaque.room : 0,
                                         foot: covered || !away ? footHeight : 0, held: held != nil)
        let wanted = PolkaFrameMotion.Shape(room: room, panel: seen && !away, foot: foot != nil && !alone && !away, bars: !away || alone)
        var shown = motion.seen ?? wanted
        if held == nil, let left = motion.footHeld { shown.room.foot = left }
        return Stand(layout: layout, safe: safe, alone: alone, window: window, wanted: wanted, shown: shown, laid: motion.laid ?? room,
                     raised: shown.room.tall ? rise : 0, sunk: shown.bars ? 0 : shelfHeight + (hasStrip ? max(stripHeight, PolkaSize.strip) : 0) + safe.bottom,
                     foot: safe.top + size.height + safe.bottom)
    }

    /// The screen is wanted otherwise: all of it goes there together, or is there at once where the screen itself is another.
    private func goes(from was: Wanted, to now: Wanted, _ stand: Stand) {
        if let held = now.held { motion.footHeld = held }
        // Under the finger it is drawn where that is, and the notes with it.
        if was != now, was.shape == now.shape, now.held != nil { return }
        if let held = was.held, now.held == nil { motion.footStands(held) }
        // Another room: it has its height there at once.
        if was.height != now.height, was.held == nil, was.shape.foot, now.shape.foot { motion.footStands(now.shape.room.foot) }
        motion.go(to: now.shape, still: still || covered || was.width != now.width || was.alone != now.alone || now.held != nil, notes: notes) { from in
            var left = insets(stand.laid, stand)
            if let held = was.held { left.bottom = max(left.bottom, held) }
            let room = stand.layout.room, from = was.held == nil ? from : nil
            let place = CGRect(x: left.leading, y: left.top, width: room.width - left.leading - left.trailing, height: room.height - left.top - left.bottom)
            return motion.picture(of: notes, at: place, safeTop: stand.safe.top, from: from)
        }
    }

    /// The page's white comes and goes with the bars.
    private func ground(_ end: VerticalEdge, _ stand: Stand) -> Color {
        !fills && (bare || !stand.shown.bars) && !themed.contains(VerticalEdge.Set(end)) ? PolkaColor.page : PolkaColor.paper
    }

    /// What the content laid out as `laid` leaves of its place on every side: a panel's room beside it; less than none at the foot where it has the
    /// bars' room too, and on every side where it takes the whole screen, but what it leaves `clear`.
    private func insets(_ laid: PolkaFrameMotion.Room, _ stand: Stand) -> EdgeInsets {
        guard laid.filled else {
            var left = laid.beside ? stand.layout.notesInset : EdgeInsets()
            left.top += laid.lowered
            left.bottom += laid.foot - (laid.tall ? tallBy : 0)
            return left
        }
        let safe = stand.safe, top = max(clear.top, laid.lowered)
        return EdgeInsets(top: (top > 0 ? top : -safe.top) - PolkaSize.topbar, leading: -safe.leading,
                          bottom: clear.bottom - (shelfHeight + stripRest + safe.bottom), trailing: -safe.trailing)
    }

    /// The plaque under the top bar, or in its place with the bars away, and beside a side panel. It comes in the last part of the frame's motion, as the notes are
    /// nearly there, and goes with it.
    private func plaque(_ stand: Stand) -> some View {
        let window = stand.window && !away, beside = stand.shown.panel ? stand.layout.side ?? 0 : 0
        let comes = PolkaMotion.panelMove.speed(1 / (1 - PolkaTakeMeasure.plaqueComes)).delay(PolkaMotion.panel * PolkaTakeMeasure.plaqueComes)
        return ZStack {
            if let plaque {
                plaque.view.polkaOnPage(!window && !fills)
                    .transition(still ? AnyTransition.identity : .asymmetric(insertion: .opacity.animation(comes), removal: .opacity.animation(PolkaMotion.panelMove)))
            }
        }
        .padding(.leading, PolkaTakeMeasure.plaqueEnd)
        .padding(.trailing, PolkaTakeMeasure.plaqueEnd + (window ? 0 : beside))
        .padding(.top, window ? 0 : (stand.shown.bars ? PolkaSize.topbar : 0) + PolkaFramePlaque.gap)
        .padding(.bottom, window ? shelfHeight + stripRest + PolkaFramePlaque.gap : 0)
    }

    /// The top bar in its place or over the screen's edge.
    private func top(_ stand: Stand) -> some View {
        let lift = stand.shown.bars ? 0 : PolkaSize.topbar + stand.safe.top
        return header(stand.layout.landscape)
            .environment(\.polkaPanelsAway, away)
            .offset(y: -lift)
            .overlay { paper }
            // Over the content as it goes; and its buttons take a touch a little under them (PolkaPress), before the content.
            .zIndex(1)
    }

    /// The strip's room and the shelf in its place or under the screen's foot.
    @ViewBuilder private func bottom(_ stand: Stand) -> some View {
        if hasStrip { Color.clear.frame(height: PolkaSize.stripRest) }
        shelf()
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { shelfHeight = $0 }
            .polkaAway(away, slides: true)
            .offset(y: stand.sunk)
    }

    /// The open panel in its place under the top bar, at the side or over the whole width in a window, or on its way there or out, closed
    /// already. The same view in both places, so a turn of the iPad keeps all it holds.
    private func comes(_ stand: Stand) -> some View {
        let open = panelOpen && !alone, unseen = away || panelBehind || !open
        let layout = stand.layout, window = layout.side == nil, there = stand.shown.panel
        return ZStack {
            if let panel = last.panel(open ? panel(layout) : nil, held: motion.holdsPanel && !alone) {
                panel
                    .environment(\.polkaPanelLeave, window ? leave : nil)
                    .environment(\.polkaPanelsAway, unseen)
                    .frame(width: layout.side ?? layout.room.width, height: layout.room.height)
                    .polkaWindow(window, seen: !unseen, top: stand.safe.top + PolkaSize.topbar, screen: stand.foot)
                    .padding(.top, PolkaSize.topbar)
                    .polkaAway(unseen, slides: true)
                    .offset(x: there || window ? 0 : (layout.side ?? 0) + stand.safe.trailing, y: there || !window ? 0 : stand.foot)
            }
        }
    }

    /// What stands at the content's foot, in its place or on its way there from under the screen's foot, or out, closed already.
    private func rises(_ stand: Stand) -> some View {
        let unseen = away || foot == nil
        return ZStack {
            if let foot = lastFoot.panel(alone ? nil : foot, held: motion.holdsFoot && !alone) {
                foot.view
                    .environment(\.polkaPanelsAway, unseen)
                    .frame(width: stand.layout.room.width, height: foot.drawn(in: stand.layout.room, held: held, shown: stand.shown))
                    .polkaSurface(.popover, in: UnevenRoundedRectangle(topLeadingRadius: PolkaRadius.xl, topTrailingRadius: PolkaRadius.xl))
                    .polkaAway(unseen, slides: true)
                    .offset(y: stand.shown.foot ? 0 : stand.foot)
            }
        }
    }

    /// The clean paper over a place whose panel is away and the content does not take.
    @ViewBuilder private var paper: some View {
        if away, !fills, notes == nil { PolkaCleanPaper(touched: bringBack) }
    }
}

/// The panel a frame built last, held while it goes away though its screen has closed it.
@MainActor
private final class PolkaLastPanel<Panel> {
    private var last: Panel?

    /// The panel to draw: the open one (`now`), else the last one while it is `held`. Keeps it.
    func panel(_ now: Panel?, held: Bool) -> Panel? {
        last = now ?? (held ? last : nil)
        return last
    }
}

/// Cuts a content at its place, and `past` its foot where it has the bars' room there, as far as they are gone; not one that can go past
/// every side of it (`PolkaPieceFrame.fills`).
private struct PolkaContentEdge: ViewModifier {
    let clips: Bool
    let past: CGFloat

    func body(content: Content) -> some View {
        if clips { content.clipShape(Edge(past: past)) } else { content }
    }

    private struct Edge: Shape {
        var past: CGFloat

        var animatableData: CGFloat {
            get { past }
            set { past = newValue }
        }

        func path(in rect: CGRect) -> Path {
            Path(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height + past))
        }
    }
}
