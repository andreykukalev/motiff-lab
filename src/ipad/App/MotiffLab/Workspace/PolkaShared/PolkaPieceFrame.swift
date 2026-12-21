import SwiftUI

/// The piece screen's one layout (kit rules, «Области» and «Платформа и экран»; canvas B-01, B-62, B-145, P-01, P-02),
/// whatever the piece shows, its notes (PolkaPieceScreen) or its recording (PolkaRecordingScreen): the top bar, the
/// content at the width the panel leaves, the whole-piece strip where there is one, and the shelf; the panel beside
/// the content in landscape, under it in portrait. A screen's notice stands over the foot of its content
/// (PolkaPieceOverFoot), laid there by the screen. One layout for both orientations, so the
/// content's view stays the same view through a turn of the iPad. What floats over (the dialogs) stands over the whole
/// screen, which alone ignores the keyboard, so a dialog with a field moves into the room the keyboard leaves and the
/// content keeps its shape. Under another screen of the piece (`covered`: the notes under a recording) it builds the
/// content alone, where it stands. It only places: every state is its slots' owners'.
struct PolkaPieceFrame<Header: View, Content: View, Panel: View, Strip: View, Shelf: View, Over: View>: View {
    /// Only the content shows, with nothing around it (sight-reading, B-27).
    let bare: Bool
    /// Another screen of the piece stands over this one (a recording's over the notes'): only the content is built, in
    /// the place and at the size it has with everything around it, so its view stays the same view and nothing that is
    /// covered is there for VoiceOver, a keyboard or a switch to reach. Hiding them from accessibility left them in
    /// the tree the UI tests read (walk runs 50052373296 and 50058577721).
    let covered: Bool
    let panelOpen: Bool
    let panelHeight: PolkaPanelHeight
    /// The height of the system the high panel leaves over it in portrait (the notes'); nil until it is read.
    let line: CGFloat?
    let hasStrip: Bool
    /// The screen's shape as laid out, first and after each turn of the iPad.
    let turned: (_ landscape: Bool) -> Void
    let header: (_ landscape: Bool) -> Header
    /// The content, given where the panel stands and whether one is open, for what it does around the panel itself.
    let content: (_ layout: PolkaPiecePanelLayout, _ panelOpen: Bool) -> Content
    let panel: (PolkaPiecePanelLayout) -> Panel
    let strip: () -> Strip
    let shelf: (_ landscape: Bool) -> Shelf
    let over: () -> Over

    init(bare: Bool = false, covered: Bool = false, panelOpen: Bool = false, panelHeight: PolkaPanelHeight = .normal,
         line: CGFloat? = nil, hasStrip: Bool = false, turned: @escaping (_ landscape: Bool) -> Void = { _ in },
         @ViewBuilder header: @escaping (_ landscape: Bool) -> Header,
         @ViewBuilder content: @escaping (_ layout: PolkaPiecePanelLayout, _ panelOpen: Bool) -> Content,
         @ViewBuilder panel: @escaping (PolkaPiecePanelLayout) -> Panel,
         @ViewBuilder strip: @escaping () -> Strip,
         @ViewBuilder shelf: @escaping (_ landscape: Bool) -> Shelf,
         @ViewBuilder over: @escaping () -> Over) {
        self.bare = bare
        self.covered = covered
        self.panelOpen = panelOpen
        self.panelHeight = panelHeight
        self.line = line
        self.hasStrip = hasStrip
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
            if !covered { over() }
        }
        .polkaPopoverHost()
    }

    /// The top bar, the content with the panel, the strip and the shelf.
    private var screen: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width > proxy.size.height
            let around = PolkaSize.topbar + (hasStrip ? PolkaMeasure.stripBeforePupitr : 0) + PolkaSize.shelfHeight(landscape: wide)
            let room = CGSize(width: proxy.size.width, height: max(proxy.size.height - (bare ? 0 : around), 0))
            let layout = PolkaPiecePanelLayout(room: room, landscape: wide, chosen: panelHeight, line: line)
            let open = panelOpen && !bare
            let alone = bare || covered
            VStack(spacing: 0) {
                if !alone { header(wide) }
                ZStack(alignment: wide ? .trailing : .bottom) {
                    content(layout, open)
                        .padding(open ? layout.notesInset : EdgeInsets())
                    if open, !covered { panel(layout) }
                }
                .frame(height: room.height)
                .clipped()
                if !alone {
                    if hasStrip { strip() }
                    shelf(wide)
                }
            }
            // Covered, the content stays under the top bar's place, which is not built.
            .padding(.top, covered && !bare ? PolkaSize.topbar : 0)
            .onChange(of: wide, initial: true) { _, now in turned(now) }
        }
        .background(PolkaColor.paper)
    }
}

/// What stands over the foot of a piece screen's content, above the shelf and never on it, whose controls stay in reach
/// (kit rules, «Компоненты и состояния»; B-103, B-105): one under another from the content's lower edge, the kit's `md`
/// from its edges. A screen lays it over its content: the notes' with all that stands over the notes
/// (PolkaPieceOverNotes), the recording's with its notice.
struct PolkaPieceOverFoot<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: PolkaSpace.sm) {
            Spacer(minLength: 0)
            content()
        }
        .padding(PolkaSpace.md)
    }
}

/// A session's notice as a piece screen shows it (kit rules, «Уведомление»), the notes' or the recording's: the words,
/// and the way back when the notice has one, by the name it gives («Убрать такт 9», a recording's «Вернуть прежний») or
/// «Вернуть прежнее», else what the screen offers with it (`offer`: a name for the mark a recording's notice tells of).
struct PolkaPieceTold: View {
    let notice: PolkaSessionNotice
    let text: UIText
    let bringBack: () -> Void
    var offer: PolkaAction?

    var body: some View {
        PolkaNotice(text: notice.text,
                    action: notice.bringsBack ? PolkaAction(title: notice.backTitle ?? text["polkaPiece.bringBack"], perform: bringBack) : offer)
            .id(notice.id)
    }
}
