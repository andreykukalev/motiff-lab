import SwiftUI

/// The piece screen of the kit «Полка» (version 2.0, stage 1; kit rules «Области», canvas B-01, B-62, B-63, B-65, P-01,
/// P-02): the top bar, the notes at the width the panel leaves, the whole-piece strip and the shelf, in both orientations.
/// One layout for both, so the notes' web view stays the same view through a turn of the iPad: the place in the notes
/// (the page keeps its view on a resize, page-layout.ts `keepView`), the place chosen and the open panel all stay, and the
/// page is told the view for the new shape («Вид страницы»). A notice over the shelf says when the place was replaced or
/// cleared, with the way back.
struct PolkaPieceScreen: View {
    @StateObject private var session: PolkaPieceSession
    @ObservedObject private var pageViews = PageViewModel.shared
    let back: () -> Void
    /// The open panel's title; nil while none is open. Stage 1 has no panel of its own: a Debug build opens a sample one
    /// with `-ml-polka-panel`, for the pictures of its place (PolkaLibraryRoot).
    @State private var panel: String?
    @State private var panelHeight: CGFloat?
    @State private var landscape: Bool?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    init(piece: OpenPiece, panel: String? = nil, back: @escaping () -> Void) {
        _session = StateObject(wrappedValue: PolkaPieceSession(piece: piece))
        _panel = State(initialValue: panel)
        self.back = back
    }

    private var text: UIText { session.text }

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width > proxy.size.height
            let shelf = PolkaPieceShelf<EmptyView, EmptyView>.height(landscape: wide)
            let room = CGSize(width: proxy.size.width, height: max(proxy.size.height - PolkaSize.topbar - PolkaSize.strip - shelf, 0))
            let layout = PolkaPiecePanelLayout(room: room, landscape: wide, chosen: panelHeight)
            VStack(spacing: 0) {
                PolkaPieceTopBar(title: session.piece.title, subtitle: session.piece.own?.composer,
                                 back: PolkaAction(title: text["polkaPiece.library"], perform: back)) { EmptyView() }
                ZStack(alignment: wide ? .trailing : .bottom) {
                    PolkaPieceNotes(session: session, dark: colorScheme == .dark)
                        .padding(panel == nil ? EdgeInsets() : layout.notesInset)
                    if let panel { panelView(panel, layout: layout) }
                }
                .frame(height: room.height)
                .clipped()
                PolkaPieceStrip(session: session)
                PolkaPieceShelf(session: session, landscape: wide)
                    .overlay(alignment: .top) { notice }
            }
            .onChange(of: wide, initial: true) { _, now in turned(landscape: now) }
        }
        .background(PolkaColor.paper)
        .polkaPopoverHost()
        .task { await session.appeared() }
        .onDisappear { session.disappeared() }
        .onChange(of: scenePhase) { _, phase in session.scenePhaseChanged(phase) }
        .onChange(of: pageViews.settings) { _, _ in showPageView() }
    }

    @ViewBuilder private var notice: some View {
        if let shown = session.notice {
            PolkaNotice(text: shown.text, action: PolkaAction(title: text["polkaPiece.bringBack"], perform: session.bringBack))
                .padding(.horizontal, PolkaSpace.lg)
                .alignmentGuide(.top) { $0[.bottom] + PolkaSpace.sm }
                .id(shown.id)
        }
    }

    private func panelView(_ title: String, layout: PolkaPiecePanelLayout) -> some View {
        PolkaPiecePanelHost(layout: layout, title: title, icon: nil, text: text,
                            close: { panel = nil }, resize: { panelHeight = $0 }) {
            EmptyView()
        }
        .onAppear { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
    }

    /// The iPad turned (or the screen first laid out): the page gets the view for the new shape; the notes keep their
    /// place (the page's own `keepView`), the place chosen and the panel theirs, as this screen's state.
    private func turned(landscape now: Bool) {
        let first = landscape == nil
        landscape = now
        guard !first else {
            showPageView()
            return
        }
        let state = PolkaSpeed.begin(PolkaSpeed.rotation)
        showPageView()
        Task {
            await session.readView()
            PolkaSpeed.end(PolkaSpeed.rotation, state)
        }
    }

    private func showPageView() {
        session.score.showPageView(pageViews.settings.shown(landscape: landscape ?? true))
    }
}
