import SwiftUI

/// The piece screen's one layout (kit rules, «Области» and «Платформа и экран»; canvas B-01, B-62, B-145, P-01, P-02),
/// whatever the piece shows, its notes (PolkaPieceScreen) or its recording (PolkaRecordingScreen): the top bar, the
/// content at the width the panel leaves, the whole-piece strip where there is one, and the shelf, with over it the
/// notice of a screen whose content draws none (the notes' is among what stands over the notes, PolkaPieceOverNotes);
/// the panel beside the content in landscape, under it in portrait. One layout for both orientations, so the
/// content's view stays the same view through a turn of the iPad. What floats over (the dialogs) stands over the whole
/// screen, which alone ignores the keyboard, so a dialog with a field moves into the room the keyboard leaves and the
/// content keeps its shape. It only places: every state is its slots' owners'.
struct PolkaPieceFrame<Header: View, Content: View, Panel: View, Strip: View, Shelf: View, Over: View>: View {
    /// Only the content shows, with nothing around it (sight-reading, B-27).
    let bare: Bool
    let panelOpen: Bool
    let panelHeight: PolkaPanelHeight
    /// The height of the system the high panel leaves over it in portrait (the notes'); nil until it is read.
    let line: CGFloat?
    let hasStrip: Bool
    /// The notice above the shelf, for a screen whose content does not draw its own.
    let notice: PolkaPieceFrameNotice?
    /// The screen's shape as laid out, first and after each turn of the iPad.
    let turned: (_ landscape: Bool) -> Void
    let header: (_ landscape: Bool) -> Header
    /// The content, given where the panel stands and whether one is open, for what it does around the panel itself.
    let content: (_ layout: PolkaPiecePanelLayout, _ panelOpen: Bool) -> Content
    let panel: (PolkaPiecePanelLayout) -> Panel
    let strip: () -> Strip
    let shelf: (_ landscape: Bool) -> Shelf
    let over: () -> Over

    init(bare: Bool = false, panelOpen: Bool = false, panelHeight: PolkaPanelHeight = .normal, line: CGFloat? = nil,
         hasStrip: Bool = false, notice: PolkaPieceFrameNotice? = nil, turned: @escaping (_ landscape: Bool) -> Void = { _ in },
         @ViewBuilder header: @escaping (_ landscape: Bool) -> Header,
         @ViewBuilder content: @escaping (_ layout: PolkaPiecePanelLayout, _ panelOpen: Bool) -> Content,
         @ViewBuilder panel: @escaping (PolkaPiecePanelLayout) -> Panel,
         @ViewBuilder strip: @escaping () -> Strip,
         @ViewBuilder shelf: @escaping (_ landscape: Bool) -> Shelf,
         @ViewBuilder over: @escaping () -> Over) {
        self.bare = bare
        self.panelOpen = panelOpen
        self.panelHeight = panelHeight
        self.line = line
        self.hasStrip = hasStrip
        self.notice = notice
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
            over()
        }
        .polkaPopoverHost()
    }

    /// The top bar, the content with the panel, the strip and the shelf.
    private var screen: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width > proxy.size.height
            let around = PolkaSize.topbar + (hasStrip ? PolkaSize.strip : 0) + PolkaPieceShelf.height(landscape: wide)
            let room = CGSize(width: proxy.size.width, height: max(proxy.size.height - (bare ? 0 : around), 0))
            let layout = PolkaPiecePanelLayout(room: room, landscape: wide, chosen: panelHeight, line: line)
            let open = panelOpen && !bare
            VStack(spacing: 0) {
                if !bare { header(wide) }
                ZStack(alignment: wide ? .trailing : .bottom) {
                    content(layout, open)
                        .padding(open ? layout.notesInset : EdgeInsets())
                    if open { panel(layout) }
                }
                .frame(height: room.height)
                .clipped()
                if !bare {
                    if hasStrip { strip() }
                    shelf(wide).overlay(alignment: .top) { noticeView }
                }
            }
            .onChange(of: wide, initial: true) { _, now in turned(now) }
        }
        .background(PolkaColor.paper)
    }

    /// The notice above the shelf, over the foot of the content (kit rules, «Уведомление»): it never lies on the shelf.
    @ViewBuilder private var noticeView: some View {
        if let notice {
            PolkaNotice(text: notice.text, action: notice.action)
                .padding(.horizontal, PolkaSpace.lg)
                .alignmentGuide(.top) { $0[.bottom] + PolkaSpace.sm }
                .id(notice.id)
        }
    }
}

/// What the frame shows above the shelf: the words, what makes one notice another, and their action («Вернуть прежнее»)
/// when they have one.
struct PolkaPieceFrameNotice {
    let text: String
    let id: UUID
    var action: PolkaAction?
}
