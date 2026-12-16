import SwiftUI

/// The piece screen of the kit «Полка» (version 2.0, stage 1; kit rules «Области», canvas B-01, B-62, B-63, B-65, P-01,
/// P-02): the top bar, the notes at the width the panel leaves, the whole-piece strip and the shelf, in both orientations.
/// One layout for both, so the notes' web view stays the same view through a turn of the iPad: the place in the notes
/// (the page keeps its view on a resize, page-layout.ts `keepView`), the place chosen and the open panel all stay, and the
/// page is told the view for the new shape («Вид страницы»). A notice over the shelf says what changed (the place replaced
/// or cleared, with the way back) and that the sound is loading (B-14). Over the notes stands what PolkaPieceOverNotes
/// draws; in sight-reading (B-27) only the notes show, under their cover. «Что делает касание» (B-70) and «Свой темп» of
/// «Скорость» are dialogs over the whole screen; a dialog's keyboard is not the screen's, which keeps its shape under it,
/// and so its orientation, while the dialog moves into the room the keyboard leaves.
struct PolkaPieceScreen: View {
    /// The panel open: «Скорость» (B-65), or a Debug build's sample panel by its title.
    enum Panel: Equatable {
        case speed
        case sample(String)
    }

    /// The dialog over the whole screen: «Что делает касание», or «Свой темп» for the piece's tempo as read.
    enum Dialog {
        case touches
        case ownTempo(TempoReading)
    }

    @StateObject private var session: PolkaPieceSession
    @ObservedObject private var pageViews = PageViewModel.shared
    let details: PolkaPieceDetails?
    let back: () -> Void
    /// The open panel; nil while none is open. A Debug build opens a sample one with `-ml-polka-panel`, for the pictures of
    /// its place (PolkaLibraryRoot).
    @State private var panel: Panel?
    /// The panel's height in portrait as chosen, kept through a turn (kit rules, «Поворот сохраняет выбранную высоту»), and
    /// the height of the system with the place the high one leaves above it, as last read.
    @State private var panelHeight = PolkaPanelHeight.normal
    @State private var placeLine: CGFloat?
    /// The dialog shown over the screen; nil while none is.
    @State private var dialog: Dialog?
    @State private var landscape: Bool?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    init(piece: OpenPiece, panel: String? = nil, details: PolkaPieceDetails? = nil, back: @escaping () -> Void) {
        _session = StateObject(wrappedValue: PolkaPieceSession(piece: piece))
        _panel = State(initialValue: panel.map(Panel.sample))
        self.details = details
        self.back = back
    }

    private var text: UIText { session.text }

    var body: some View {
        ZStack {
            screen.ignoresSafeArea(.keyboard)
            dialogView
        }
        .polkaPopoverHost()
        .task { await session.appeared() }
        .onDisappear { session.disappeared() }
        .onChange(of: scenePhase) { _, phase in session.scenePhaseChanged(phase) }
        .onChange(of: details?.title) { _, title in if let title { session.retitled(title) } }
        .onChange(of: details?.told) { _, told in if let told { session.show(told) } }
        .onChange(of: pageViews.settings) { _, _ in showPageView() }
        .onChange(of: pageViews.concert, initial: true) { _, on in
            session.score.showConcert(on)
            showPageView()
        }
    }

    /// The top bar, the notes with the panel, the strip and the shelf.
    private var screen: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width > proxy.size.height
            let sight = pageViews.concert
            let chrome = sight ? 0 : PolkaSize.topbar + PolkaSize.strip + PolkaPieceShelf.height(landscape: wide)
            let room = CGSize(width: proxy.size.width, height: max(proxy.size.height - chrome, 0))
            let layout = PolkaPiecePanelLayout(room: room, landscape: wide, chosen: panelHeight, line: placeLine)
            let open = sight ? nil : panel
            VStack(spacing: 0) {
                if !sight { PolkaPieceHeader(session: session, landscape: wide, details: details, touches: openTouchGuide, back: back) }
                ZStack(alignment: wide ? .trailing : .bottom) {
                    PolkaPieceNotes(session: session, dark: colorScheme == .dark)
                        .accessibilityHidden(sight)
                        .overlay { if sight { PolkaSightReading(session: session) } else { PolkaPieceOverNotes(session: session) } }
                        .padding(open == nil ? EdgeInsets() : layout.notesInset)
                        .modifier(PolkaPiecePlaceLineReader(session: session, active: !wide && open != nil && panelHeight == .high,
                                                            notesHeight: room.height - layout.height) { placeLine = $0 })
                    if let open { panelView(open, layout: layout) }
                }
                .frame(height: room.height)
                .clipped()
                if !sight {
                    PolkaPieceStrip(session: session)
                    PolkaPieceShelf(session: session, landscape: wide, openSpeed: openSpeed)
                        .overlay(alignment: .top) { notice }
                }
            }
            .onChange(of: wide, initial: true) { _, now in turned(landscape: now) }
        }
        .background(PolkaColor.paper)
    }

    @ViewBuilder private var dialogView: some View {
        switch dialog {
        case .touches:
            PolkaTouchGuide(text: text) { dialog = nil }
        case .ownTempo(let reading):
            PolkaOwnTempo(reading: reading, text: text, set: { session.player.tempo.percent = $0 }, close: { dialog = nil })
        case nil:
            EmptyView()
        }
    }

    /// The notice over the shelf: what the session tells, else that the sound is still loading (B-14).
    @ViewBuilder private var notice: some View {
        if let shown = session.notice {
            PolkaNotice(text: shown.text,
                        action: shown.bringsBack ? PolkaAction(title: text["polkaPiece.bringBack"], perform: session.bringBack) : nil)
                .padding(.horizontal, PolkaSpace.lg)
                .alignmentGuide(.top) { $0[.bottom] + PolkaSpace.sm }
                .id(shown.id)
        } else if !session.ready, !session.soundFailed {
            PolkaNotice(text: text["polkaPiece.soundLoading"])
                .padding(.horizontal, PolkaSpace.lg)
                .alignmentGuide(.top) { $0[.bottom] + PolkaSpace.sm }
        }
    }

    private func openSpeed() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        panel = .speed
    }

    private func enterOwnTempo() {
        dialog = session.player.tempo.reading.map(Dialog.ownTempo)
    }

    private func openTouchGuide() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        dialog = .touches
    }

    @ViewBuilder private func panelView(_ open: Panel, layout: PolkaPiecePanelLayout) -> some View {
        switch open {
        case .speed:
            PolkaSpeedPanelHost(session: session, layout: layout, enterOwn: enterOwnTempo, close: { panel = nil },
                                resize: { panelHeight = $0 })
        case .sample(let title):
            PolkaPiecePanelHost(layout: layout, title: title, icon: nil, text: text,
                                close: { panel = nil }, resize: { panelHeight = $0 }) {
                EmptyView()
            }
            .onAppear { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        }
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

    /// «Вид страницы» for the screen's shape; sight-reading turns the pages one at a time, whatever was chosen, as its cover
    /// turns them by a tap or a swipe.
    private func showPageView() {
        var shown = pageViews.settings.shown(landscape: landscape ?? true)
        if pageViews.concert { shown.turning = .pages }
        session.score.showPageView(shown)
    }
}

extension PolkaPieceScreen {
    /// What the piece screen takes of the screen around the notes' page, for «Ноты крупнее» (`ScreenPage.room`): the top
    /// row, the strip and the shelf as landscape lays them, the page's margin (score.css, `space.lg`) and the status
    /// bar's height where it is hidden. The app hands it over as it starts.
    static let pageRoom = ScreenPage.Room(strips: PolkaSize.topbar + PolkaSize.strip + PolkaSize.shelf, margin: PolkaSpace.lg, statusBar: PolkaSpace.xxl)
}
