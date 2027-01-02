import SwiftUI

/// The piece screen of the kit «Полка» for a piece's notes (version 2.0, stage 1; canvas B-01, B-62, B-63, B-65, P-01,
/// P-02), laid out by the piece screen's one frame (PolkaPieceFrame), which a recording's screen shares: the top bar, the
/// notes at the width the panel leaves, the piece's map and the shelf. The notes' web view stays the same view through a turn of the iPad:
/// the place in the notes (page-layout.ts `keepView`), the place chosen and the open panel all stay, and the page is told the view for the new
/// shape («Вид страницы»). Over the notes stands what PolkaPieceOverNotes draws; the light notices stand on the
/// map's line (PolkaPieceFoot, PolkaPieceLine); in sight-reading (B-27) only the notes show, under their cover. «Что делает касание» (B-70) is its dialog. A
/// recording of the piece chosen among its materials (PolkaPieceMaterials, B-10) or its PDF (PS-12) is shown by its own
/// screen over the notes' (PolkaRecordingScreen, PolkaPiecePdfScreen): under it the notes' web view stays the same view in its place and nothing else of the notes'
/// screen is built (`PolkaPieceFrame.covered`), so the notes chosen among the sources take the other screen away and are where
/// they were, their panel open as it was (the screen's state). «Фразы» (PolkaPhrasesPanel) opens from «Ещё»; two
/// of its rows marked stand side by side over the notes' place (PolkaPieceCompare), with the × in the top bar the one
/// way back; the pencil's first-open line (PolkaPencilHint, B-01) stands under the pencil once for a piece. The labels
/// of приёмы (kit «Метки приёмов»; canvas T-01, T-02, T-04, T-05): «Метка приёма» is the shelf's popover, which the
/// place's panel opens too; a sign's menu stands over the notes (PolkaPieceLabelMenu); a piece opened
/// from a label arrives at its place (`links`), and two of a label's places stand side by side as two phrases do
/// or, of different pieces, by themselves (PolkaPieceLabelCompare). «Падающие ноты» (PolkaFallingWindow) is the panel at the notes' foot, over the map
/// (`PolkaPieceFrame.foot`); what stands over the notes in their place closes it, and so does a panel at the side.
struct PolkaPieceScreen: View {
    @StateObject private var session: PolkaPieceSession
    @StateObject private var materials: PolkaPieceMaterials
    @ObservedObject private var pageViews = PageViewModel.shared
    let details: PolkaPieceDetails?
    /// The labels across the library and the ways out of the piece they give; nil with no library behind the screen.
    let links: PolkaLabelLinks?
    /// What the assistant's panel is given from outside the piece; nil: a consent of the piece's own and no way to the
    /// account.
    let assistant: PolkaAssistantLinks?
    /// Whether the piece asks where to begin as it opens: not one of the stack, which is there to go on with.
    let asks: Bool
    /// What the piece shows first in place of its notes; `landed` then says that it is shown.
    let landing: PolkaPieceLanding?
    let landed: () -> Void
    /// The project file written as the screen went (`PolkaPieceSession.disappeared`).
    let saved: @MainActor (URL) -> Void
    let back: () -> Void
    /// The open panel, kept through a turn of the iPad. A Debug build opens a sample one with `-ml-polka-panel`, for the
    /// pictures of its place (PolkaLibraryRoot).
    @State private var open: PolkaOpenPanel
    /// The dialog shown over the screen; nil while none is.
    @State private var dialog: PolkaPieceDialog?
    /// The rows of «Фразы» marked to stand side by side; nil while none are being marked.
    @State private var marked: [PhrasePlace]?
    /// What stands over the notes in their place (PolkaInsteadOfNotes).
    @StateObject private var beside = PolkaPlacesBeside()
    /// The piece's PDF, shown over the notes by «PDF | Ноты».
    @StateObject private var pdf = PolkaPdfBeside()
    /// The notes of a source that are not the main ones, shown over those.
    @StateObject private var others = PolkaOtherNotes()
    /// Which cards of «Инструменты» are open; the panel and PolkaToolsGoOn observe it, the screen does not.
    @State private var cards = PolkaToolCards()
    /// Whether «Метка приёма» of the chosen place, the shelf's popover, is open.
    @State private var labelling = false
    @State private var landscape: Bool?
    /// A panel stands beside the notes.
    @State private var besidePanel = false
    /// Off while the screen is out of sight, the library or another piece in its place (PolkaLibraryRoot).
    @Environment(\.isEnabled) private var enabled
    /// «Падающие ноты» were open before the last change (PolkaFootOrPanel).
    @State private var footStood = false
    @Environment(\.colorScheme) private var colorScheme

    init(piece: OpenPiece, panel: String? = nil, details: PolkaPieceDetails? = nil, links: PolkaLabelLinks? = nil,
         assistant: PolkaAssistantLinks? = nil, asks: Bool = true, landing: PolkaPieceLanding? = nil, landed: @escaping () -> Void = {},
         saved: @escaping @MainActor (URL) -> Void, back: @escaping () -> Void) {
        let piece = landing?.landing(piece) ?? piece
        _session = StateObject(wrappedValue: PolkaPieceSession(piece: piece, catalogue: links?.catalogue, consent: assistant?.consent))
        _materials = StateObject(wrappedValue: PolkaPieceMaterials(piece: piece, on: landing?.source ?? .notes))
        _open = State(initialValue: PolkaOpenPanel(panel.map(Panel.sample)))
        if let links, case .pair(let pair)? = links.arrival {
            _beside = StateObject(wrappedValue: PolkaPlacesBeside(PolkaPlacesBeside.shown(pair, links.catalogue, on: piece.file)))
        }
        self.details = details
        self.links = links
        self.assistant = assistant
        self.asks = asks
        self.landing = landing
        self.landed = landed
        self.saved = saved
        self.back = back
    }

    private var text: UIText { session.text }

    /// The panel seen; set, it opens or closes (`PolkaOpenPanel.shown`).
    private var panel: Panel? {
        get { open.shown }
        nonmutating set { open.shown = newValue }
    }

    var body: some View {
        let covered = materials.on != .notes
        ZStack {
            // Under a recording or the PDF only the notes' own view is built (`PolkaPieceFrame.covered`): it keeps its
            // place, and no control of the notes' screen is left under the other's.
            PolkaPanelsReader(panels: session.tools.panels) { away in
                PolkaTakePlaqueReader(takes: session.tools.takes, clean: session.sheet.eye.$on.eraseToAnyPublisher(), away: away,
                                      listed: open.shown == .tools && !covered, text: text, open: openTakes) { plaque in
                    PolkaFallingReader(window: session.tools.window) { notes(covered: covered, away: away, plaque: plaque, falling: $0) }
                }
            }
                .allowsHitTesting(!covered)
            cover
            if let dialog { PolkaPieceDialogView(dialog: dialog, session: session) { self.dialog = nil } }
        }
        .background { PolkaPieceTempoAhead(session: session) }
        .modifier(PolkaSoundsUnderLibrary(source: PolkaPieceUnderLibrary(session)))
        .modifier(PolkaPieceLands(session: session, materials: materials, landing: landing, landed: landed))
        .environment(\.polkaOpensMaterials) { opens(.materials) }
        .modifier(PolkaDraftOver(session: session, title: details?.title, assistant: assistant, materials: materials, panel: $open.shown))
        .modifier(PolkaSightUncovers(materials: materials) { beside.leave(in: session) })
        .onChange(of: materials.on, initial: true) { was, on in covers(on, after: was) }
    }

    /// What of the piece stands over its notes: one of its recordings, its PDF or other notes of it.
    @ViewBuilder private var cover: some View {
        switch materials.on {
        case .notes:
            EmptyView()
        case .recording(let recording):
            PolkaRecordingScreen(piece: session.piece, original: recording, details: details, materials: materials, back: back)
                .id(recording)
        case .others:
            if let shown = others.shown {
                PolkaOtherNotesScreen(others: others, shown: shown, materials: materials, details: details, settings: settings, back: back)
                    .modifier(PolkaGoesWithPiece(screen: PolkaPieceUnderLibrary(shown.session)))
                    .id(shown.session.piece.id)
            }
        case .pdf:
            if let pages = pdf.session {
                PolkaPiecePdfScreen(pages: pages, materials: materials, details: details, panelOpen: framePanel != nil,
                                    panelBehind: open.behind, leavePanel: leavePanel, settings: settings, takes: openTakes, back: back, panel: panels) { shelf(pages: pages) }
                    .modifier(PolkaGoesWithPiece(screen: pages))
            } else {
                // A piece that opens on its PDF, before its pages are made with the notes (`wire`).
                PolkaColor.paper.ignoresSafeArea()
            }
        }
    }

    /// The materials put `on` the screen: the notes are covered or show again, and a panel of theirs goes under the PDF.
    private func covers(_ on: PolkaPieceMaterials.Source, after was: PolkaPieceMaterials.Source) {
        defer { PolkaViewCrossing.shared.change(from: was, to: on, in: session.score.webView.window) }
        open.overPdf = on == .pdf
        switch on {
        case .notes:
            session.coverNotes(nil)
        case .recording:
            session.coverNotes(.recording)
        case .others:
            session.coverNotes(.others)
        case .pdf:
            labelling = false
            if open.kept?.standsOverPdf == false { panel = nil }
            session.coverNotes(.pdf)
        }
    }

    /// The open panel, beside or over the notes or the PDF's pages, where «Метроном» is a PDF's.
    private func panels(_ layout: PolkaPiecePanelLayout) -> some View {
        Group {
            if framePanel == .metronome, materials.on == .pdf {
                PolkaPdfMetronomePanel(layout: layout, text: text, metreKnown: true) { panel = nil }
                    .polkaPanelLeft("the PDF's metronome")
            } else if let framePanel {
                PolkaPiecePanels(session: session, selection: session.score.selectionModel, open: framePanel, layout: layout, panel: $open.shown,
                                 marked: $marked, ask: ask, pencil: turnPencil, compare: compare, assistant: assistant, materials: materials, details: details,
                                 cards: cards, overPdf: materials.on == .pdf, fall: fall)
            }
        }
        .polkaStepsBack(from: framePanel, text) { panel = $0 }
    }

    /// The shelf, of the notes or with the PDF's `pages` in its middle.
    private func shelf(pages: PolkaPdfSession? = nil) -> some View {
        PolkaPieceShelf(session: session, pages: pages,
                        placePanel: $open.shown.place,
                        labelling: Binding(get: { labelling }, set: label),
                        panel: $open, name: ask)
    }

    /// The notes' screen in the piece screen's frame; `covered` by a recording's, the notes alone, with nothing over them;
    /// with the panels round them `away`, clean paper in their places; `plaque`, the take's over them; `falling`, what the panel at their foot shows.
    private func notes(covered: Bool, away: Bool, plaque: PolkaFramePlaque?, falling: PolkaFallingWindow.View?) -> some View {
        let sight = atSight
        let foot = PolkaFootOrPanel.seesFoot(falling != nil, panel: framePanel != nil, stood: footStood)
        return PolkaPieceFrame(bare: sight, covered: covered, panelOpen: framePanel != nil && !foot, panelBehind: open.behind,
                               leave: leavePanel, hasStrip: beside.hasStrip, away: away,
                               notes: comparing ? nil : PolkaCarriedScore(score: session.score, cursor: session.tools.window.takeCursor),
                               bringBack: session.tools.panels.bringBack, plaque: plaque,
                               foot: foot ? PolkaFrameFoot.falling(falling, session) : nil,
                               hand: comparing || falling != nil ? nil : AnyView(PolkaPieceHand(session: session, choose: turnPencil)), turned: turned) { wide in
            topBar(wide: wide)
        } content: { layout, panelBeside in
            PolkaPieceNotes(session: session, spoken: !covered && !comparing, allLabelPlaces: links?.list)
                .accessibilityHidden(sight || comparing)
                .modifier(PolkaNotesRoom(isWhole: framePanel == nil && !covered && !sight && falling == nil, landscape: landscape ?? true))
                .modifier(PolkaSightPages(session: session, on: sight))
                .overlay { overNotes(sight: sight, covered: covered, cursorSign: !away && falling == nil) }
                .overlay {
                    if !sight, !covered, !comparing { PolkaScrollStrip(watch: session.sheet.scrolling) }
                }
                .overlay {
                    if !sight, !covered, !comparing, !away { PolkaPencilHintOverNotes(phrases: session.phrases, eye: session.sheet.eye, text: text).polkaOnPage() }
                }
                // «Здесь вы работали», while the trace of the work shows and a stretch of it was touched (B-106).
                .overlay {
                    if !sight, !covered, !comparing {
                        PolkaWorkTraceCard(trace: session.tools.trace, selection: session.score.selectionModel, text: text)
                            .polkaAway(away)
                    }
                }
                // Neither the stylus nor its keys and gestures act on notes that are not in view (E-stylus-15).
                .onChange(of: comparing || layout.covers(panel: panel != nil && framePanel != nil && !away), initial: true) { _, on in
                    session.score.stylus.notesAway = on
                }
                .onChange(of: layout.side == nil, initial: true) { _, window in open.isWindow = window }
                // «Две рядом» shows one page while a panel takes the other's room.
                .onChange(of: panelBeside, initial: true) { _, now in
                    guard now != besidePanel else { return }
                    besidePanel = now
                    pageView.show()
                }
        } panel: { layout in panels(layout) } strip: {
            PolkaPieceFoot(session: session, links: links, popover: panel == .place, labelling: labelling)
        } shelf: {
            shelf()
        } over: {
            if away { PolkaAwayFoot(text: text, pencil: session.score.stylus.panel, counting: session.tools.counting) { PolkaPieceTells(session: session, openNotes: {}) } }
        }
        .task {
            session.tools.acts.beside = beside
            pdf.wire(session, materials)
            others.wire(session, materials)
            await session.appeared(at: links?.arrival?.walk, asks: asks)
        }
        .onDisappear {
            session.disappeared(keeping: { [pages = pdf.session] in await pages?.stylus.leave() }, saved: saved)
            others.screenGone()
        }
        .modifier(PolkaPieceComesBack(session: session, materials: materials, beside: beside, links: links))
        .onChange(of: details?.title) { _, title in if let title { session.retitled(title) } }
        // Under a recording or other notes their screen tells it: one notice, said to VoiceOver once.
        .onChange(of: details?.told) { _, told in if let told, materials.on == .notes || materials.on == .pdf { session.show(told) } }
        .modifier(PolkaPanelsFollow(session: session, away: away, place: $open.shown.place, answer: open.kept == .assistant,
                                    open: [panel != nil, labelling, comparing]))
        .onChange(of: open.behind) { _, behind in if behind { Typing.shared.hide() } }
        // By the sign and the stylus's gestures too: nothing but the pencil's panel and the shelf stands round the notes.
        .onReceive(session.score.stylus.panel.$open.filter { $0 }) { _ in panel = nil }
        // A panel of what only the notes show or sound brings them back.
        .onChange(of: open.kept) { _, kept in
            if kept?.standsOverPdf == false, materials.on == .pdf { materials.showNotes() }
        }
        .modifier(PolkaToolsGoOn(session: session, cards: cards, open: $open, notesSeen: materials.on == .notes && !atSight, away: away))
        .modifier(PolkaWholeFollows(session: session, whole: beside.shown == .whole, open: $open))
        .modifier(PolkaAssistantMarking(session: session, open: $open))
        .modifier(PolkaNoteOpens(session: session, open: $open))
        // Its panel closed, no bars of an answer stay ringed; the answer itself is written to its end (E-assistant-15).
        .onChange(of: open.kept == .assistant) { _, open in if !open { PolkaPieceAssistant(session).clearShown() } }
        .onChange(of: pageViews.settings) { _, _ in pageView.show() }
        .onChange(of: falling) { _, _ in pageView.show() }
        .modifier(PolkaFootOrPanel(foot: falling != nil, panel: framePanel != nil, stood: $footStood, closeFoot: session.tools.window.leave) { panel = nil })
        // Two places side by side, the whole piece and sight-reading take the notes' whole room.
        .onChange(of: comparing || sight) { _, on in if on { session.tools.window.leave() } }
        .onChange(of: colorScheme, initial: true) { _, scheme in session.tools.window.falling.dark = scheme == .dark }
        .onChange(of: pageViews.concert && enabled, initial: true) { _, on in
            guard materials.on != .pdf else { return }
            session.score.showConcert(on)
            pageView.show()
            if on { PolkaPieceAssistant(session).clearShown() }
        }
    }

    /// The top bar: the notes' own, or of what stands in their place.
    @ViewBuilder private func topBar(wide: Bool) -> some View {
        if let instead {
            instead.header(title: details?.title ?? session.piece.title)
        } else {
            PolkaPieceHeader(session: session, hiding: session.tools.hiding, landscape: wide, details: details, materials: materials,
                             settings: settings, phrases: { opens(.phrases) }, whole: showWhole,
                             bookmarksOpen: open.shows(.bookmarks), bookmarks: pressBookmarks, contents: { opens(.contents) },
                             takes: openTakes, touches: openTouchGuide, pencil: turnPencil, back: back)
        }
    }

    /// The notes are read at sight; over the PDF its pages are, and the notes under it stay as they are.
    private var atSight: Bool { pageViews.concert && enabled && materials.on != .pdf }

    /// Something stands over the notes: two phrases or two places of a label side by side, or the whole piece.
    private var comparing: Bool { beside.shown != nil }

    private var instead: PolkaInsteadOfNotes? {
        beside.shown.map { PolkaInsteadOfNotes(shown: $0, beside: beside, session: session, links: links, landscape: landscape ?? true, open: $open) }
    }

    /// What stands over the notes: sight-reading's cover, what stands in their place, else the halves' names and the menu of
    /// a labelled place's sign.
    @ViewBuilder private func overNotes(sight: Bool, covered: Bool, cursorSign: Bool) -> some View {
        if sight {
            PolkaNotesSightReading(session: session).polkaOnPage()
        } else if let instead, !covered {
            instead
        } else if !covered {
            PolkaPieceOverNotes(session: session, cursorSign: cursorSign).polkaOnPage()
            PolkaPieceLabelMenu(session: session, all: { links?.list($0) }, another: { label(true) })
        }
    }

    /// «Назвать» in the place's panel, «Назвать» or «Переименовать» of a list's row: the name is asked; the place's panel goes (no popover
    /// under the dialog), a list stays, to show the name given.
    private func ask(_ asked: PolkaPieceDialog) {
        if panel == .place { panel = nil }
        if !asked.changesPiece || session.piece.triesChange() { dialog = asked }
    }

    /// «Метка приёма» of the place's panel or «Ещё метка этому месту»: it opens over the shelf, in place of the place's panel (one
    /// popover at a time), or closes.
    private func label(_ on: Bool) {
        if on, panel == .place { panel = nil }
        labelling = on
    }

    /// A panel of «Ещё» or «Закладки»: it opens in place of any other; the pencil's lens goes, which has the notes to itself.
    private func opens(_ wanted: Panel) {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        PolkaPencil(session).take(nil)
        panel = wanted
    }

    /// «Записи себя» in «Ещё» and the plaque's name: the card of «Записать себя», at the notes.
    private func openTakes() {
        session.tools.panels.bringBack()
        if materials.on == .pdf { materials.showNotes() }
        cards.show(.takes)
        opens(.tools)
    }

    /// «Падающие ноты» from their card or the rhythm's; over the PDF as by their button there.
    private func fall(_ view: PolkaFallingWindow.View) {
        if materials.on == .pdf { pdf.session?.openFalling() }
        session.openFalling(view)
    }

    /// «Закладки» of the top bar: the list opens, and seen, it closes.
    private func pressBookmarks() {
        if open.shows(.bookmarks) { open.press(.bookmarks) } else { opens(.bookmarks) }
    }

    /// «Вся пьеса» in «Ещё»: the whole piece over the notes, and the panel goes.
    private func showWhole() {
        panel = nil
        beside.showWhole(in: session)
    }

    /// «Показать рядом»: the two marked rows stand side by side over the notes, and the panel goes.
    private func compare(_ places: [PhrasePlace]) {
        panel = nil
        beside.shown = .places(places.map(\.ticks))
    }

    /// The pencil in the top bar, a tool of its panel or its ×: the pencil taken with `tool`, or put away
    /// (nil); taken, the open panel closes, «Падающие ноты» too, so nothing but the pencil's panel and the shelf stands round the notes.
    private func turnPencil(_ tool: PolkaPencilTool?) {
        if tool != nil { panel = nil }
        PolkaPencil(session).take(tool)
    }

    /// «Настройки» in «Ещё», over the piece as the assistant's account is; nil with no library behind the screen.
    private var settings: (() -> Void)? { assistant.map { links in { links.open(.settings(.account)) } } }

    private func openTouchGuide() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        dialog = .touches
    }

    /// The panel the frame lays beside or over the notes; the place's is the shelf's popover.
    private var framePanel: Panel? {
        open.kept == .place ? nil : open.kept
    }

    /// Back to the notes from a panel's window, by its × or pull or by what shows something in them.
    private func leavePanel() { open.leave() }

    /// The iPad turned, or the screen first laid out; the place chosen and the panel stay, as this screen's state.
    private func turned(_ now: Bool) {
        let first = landscape == nil
        landscape = now
        if first { pageView.show() } else { pageView.turned() }
    }

    /// The view the page is told, as the screen stands now.
    private var pageView: PolkaPiecePageView {
        PolkaPiecePageView(session: session, landscape: landscape ?? true, beside: besidePanel, atSight: atSight)
    }
}
