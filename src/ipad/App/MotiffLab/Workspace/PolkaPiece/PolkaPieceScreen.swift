import SwiftUI

/// The piece screen of the kit «Полка» for a piece's notes (version 2.0, stage 1; canvas B-01, B-62, B-63, B-65, P-01,
/// P-02), laid out by the piece screen's one frame (PolkaPieceFrame), which a recording's screen shares: the top bar, the
/// notes at the width the panel leaves, the whole-piece strip and the shelf. The notes' web view stays the same view
/// through a turn of the iPad: the place in the notes (the page keeps its view on a resize,
/// page-layout.ts `keepView`), the place chosen and the open panel all stay, and the page is told the view for the new
/// shape («Вид страницы»). Over the notes stands what PolkaPieceOverNotes draws, and over their foot the light notices
/// (PolkaPieceNotices: the sound loading, B-14), above the strip when it is open; what is told with the way back stands on
/// the strip's line (PolkaPieceFoot); the way back to the cursor and the pages in view are the open strip's (PolkaPieceStrip; Andrei's answer 6
/// of 21.12: no band under the notes); in sight-reading (B-27) only the notes show, under their cover. «Что делает касание» (B-70) and «Свой темп» of the speed's popover are its dialogs. A
/// recording of the piece chosen among its materials (PolkaPieceMaterials, B-10) or its PDF (PS-12) is shown by its own
/// screen over the notes' (PolkaRecordingScreen, PolkaPiecePdfScreen): under it the notes' web view stays the same view in its place and nothing else of the notes'
/// screen is built (`PolkaPieceFrame.covered`), so «К нотам» takes the other screen away and the notes are where
/// they were, their panel open as it was (the screen's state). «Фразы» (PolkaPhrasesPanel) opens from the open strip; two
/// of its rows marked stand side by side over the notes' place (PolkaPieceCompare), with «К нотам» in the top bar the one
/// way back; the pencil's first-open line (PolkaPencilHint, B-01) stands under the pencil once for a piece. The labels
/// of приёмы (kit «Метки приёмов»; canvas T-01, T-02, T-04, T-05): «Метка приёма» is the shelf's popover and «Найти
/// или написать свою метку» a dialog here; a sign's menu stands over the notes (PolkaPieceLabelMenu); a piece opened
/// from a label arrives at its place (`links`), and two of a label's places stand side by side as two phrases do
/// (PolkaPieceLabelCompare), «К списку» the way back.
struct PolkaPieceScreen: View {
    /// The panel open: the place's (PolkaPlacePanel: a popover over the shelf's middle in landscape, the panel from the
    /// bottom in portrait), the phrases', «Инструменты» (PolkaToolsPanel, B-06), the metronome's (PolkaMetronomePanel,
    /// B-44), «Ритм» (PolkaRhythmPanel, B-41) and its «Ритм места» (PolkaRhythmFacts, B-45), the takes'
    /// (PolkaTakesPanel, O-03), «Аккорды по кругу» (PolkaChordsPanel, B-49), or a Debug build's sample panel by its
    /// title (the speed is the shelf's popover, PolkaSpeedControl).
    enum Panel: Equatable {
        case place
        /// «Фразы», from the open strip (PolkaPhrasesPanel).
        case phrases
        case tools
        case metronome
        case rhythm
        case rhythmFacts
        case takes
        case chords
        /// «Помощь в чтении» (PolkaReadingPanel, B-22) and what it opens: «Знаки в тактах» (PolkaSignsPanel, B-107)
        /// and «Подсказка пальцев» (PolkaFingeringPanel, B-92, O-01).
        case reading
        case signs
        case fingering
        /// «Ассистент» (PolkaAssistantPanel, B-24, B-04).
        case assistant
        case sample(String)

        /// Whether it opens over the piece's PDF too (PS-12); the others are of what only the notes show.
        var standsOverPdf: Bool { [.tools, .metronome, .takes, .assistant].contains(self) }
    }

    @StateObject private var session: PolkaPieceSession
    @StateObject private var materials: PolkaPieceMaterials
    @ObservedObject private var pageViews = PageViewModel.shared
    let details: PolkaPieceDetails?
    /// The labels across the library and the ways out of the piece they give; nil with no library behind the screen.
    let links: PolkaLabelLinks?
    /// What the assistant's panel is given from outside the piece; nil: a consent of the piece's own and no way to the
    /// account.
    let assistant: PolkaAssistantLinks?
    /// A recording just added to the piece from outside (PolkaIntake), which the screen shows once the piece's
    /// materials are read with it; `landed` then says that it is shown.
    let landing: String?
    let landed: () -> Void
    /// The project file written as the screen went (`PolkaPieceSession.disappeared`).
    let saved: @MainActor (URL) -> Void
    let back: () -> Void
    /// The open panel; nil while none is open. A Debug build opens a sample one with `-ml-polka-panel`, for the pictures of
    /// its place (PolkaLibraryRoot).
    @State private var panel: Panel?
    /// The panel's height in portrait as chosen, kept through a turn (kit rules, «Поворот сохраняет выбранную высоту»), and
    /// the height of the system with the place the high one leaves above it, as last read.
    @State private var panelHeight = PolkaPanelHeight.normal
    @State private var placeLine: CGFloat?
    /// The dialog shown over the screen; nil while none is.
    @State private var dialog: PolkaPieceDialog?
    /// The rows of «Фразы» marked to stand side by side; nil while none are being marked.
    @State private var marked: [PhrasePlace]?
    /// The two places shown side by side over the notes: two phrases (PolkaPieceCompare) or two places of a label
    /// (PolkaPieceLabelCompare).
    @StateObject private var beside = PolkaPlacesBeside()
    /// The piece's PDF, shown over the notes by «PDF | Ноты».
    @StateObject private var pdf = PolkaPdfBeside()
    /// «Метка приёма» of the chosen place is open (the shelf's popover).
    @State private var labelPicker = false
    @State private var landscape: Bool?
    /// The piece's materials have been read once, as the notes landed.
    @State private var materialsRead = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    init(piece: OpenPiece, panel: String? = nil, details: PolkaPieceDetails? = nil, links: PolkaLabelLinks? = nil,
         assistant: PolkaAssistantLinks? = nil, landing: String? = nil, landed: @escaping () -> Void = {},
         saved: @escaping @MainActor (URL) -> Void, back: @escaping () -> Void) {
        _session = StateObject(wrappedValue: PolkaPieceSession(piece: piece, catalogue: links?.catalogue, consent: assistant?.consent))
        _materials = StateObject(wrappedValue: PolkaPieceMaterials(piece: piece))
        _panel = State(initialValue: panel.map(Panel.sample))
        if case .pair(let pair)? = links?.arrival { _beside = StateObject(wrappedValue: PolkaPlacesBeside(.labelled(pair))) }
        self.details = details
        self.links = links
        self.assistant = assistant
        self.landing = landing
        self.landed = landed
        self.saved = saved
        self.back = back
    }

    private var text: UIText { session.text }

    var body: some View {
        let covered = materials.on != .notes
        ZStack {
            // Under a recording or the PDF only the notes' own view is built (`PolkaPieceFrame.covered`): it keeps its
            // place, and no control of the notes' screen is left under the other's.
            PolkaPanelsReader(panels: session.tools.panels) { away in notes(covered: covered, away: away) }
                .allowsHitTesting(!covered)
            cover
            if let dialog { PolkaPieceDialogView(dialog: dialog, session: session, catalogue: links?.catalogue) { self.dialog = nil } }
        }
        .background { PolkaPieceSpeedAhead(session: session) }
        .task(id: landing) {
            // Once the notes have landed with their marks: the materials' call to music-core is not in a piece's opening.
            // Again for a recording added from outside, which is then shown; not when that is done (`landing` nil again).
            guard landing != nil || !materialsRead else { return }
            _ = await session.score.whenRendered()
            guard !Task.isCancelled else { return }
            await materials.read()
            materialsRead = true
            guard let landing, !Task.isCancelled else { return }
            materials.show(recording: landing)
            landed()
        }
        .onChange(of: materials.on) { _, on in covers(on) }
    }

    /// What of the piece stands over its notes: one of its recordings or its PDF.
    @ViewBuilder private var cover: some View {
        switch materials.on {
        case .notes:
            EmptyView()
        case .recording(let recording):
            PolkaRecordingScreen(piece: session.piece, original: recording, details: details, materials: materials,
                                 back: materials.showNotes)
                .id(recording)
        case .pdf:
            if let pages = pdf.session {
                PolkaPiecePdfScreen(pages: pages, materials: materials, details: details, panelOpen: framePanel != nil,
                                    panelHeight: panelHeight, back: back, panel: panels) { shelf($0, pages: pages) }
            }
        }
    }

    /// The materials put `on` the screen: the notes are covered or show again, and a panel of theirs goes under the PDF.
    private func covers(_ on: PolkaPieceMaterials.Source) {
        switch on {
        case .notes:
            session.coverNotes(nil)
        case .recording:
            session.coverNotes(.recording)
        case .pdf:
            labelPicker = false
            if panel?.standsOverPdf == false { panel = nil }
            session.coverNotes(.pdf)
        }
    }

    /// The open panel, beside or under the notes or the PDF's pages.
    @ViewBuilder private func panels(_ layout: PolkaPiecePanelLayout) -> some View {
        if let open = framePanel {
            PolkaPiecePanels(session: session, selection: session.score.selectionModel, open: open, layout: layout, panel: $panel,
                             panelHeight: $panelHeight, marked: $marked, name: askName,
                             pencil: turnPencil, compare: compare, assistant: assistant, details: details,
                             rename: { dialog = .conversation($0) })
        }
    }

    /// The shelf, of the notes or with the PDF's `pages` in its middle.
    private func shelf(_ wide: Bool, pages: PolkaPdfSession? = nil) -> some View {
        PolkaPieceShelf(session: session, landscape: wide, pages: pages,
                        placePanel: Binding(get: { panel == .place }, set: { open in
                            if open { panel = .place } else if panel == .place { panel = nil }
                        }),
                        labelPicker: Binding(get: { labelPicker }, set: openLabelPicker),
                        panel: $panel, askTempo: askTempo, name: askName, writeLabel: writeLabel)
    }

    /// The notes' screen in the piece screen's frame; `covered` by a recording's, the notes alone, with nothing over them;
    /// with the panels round them `away`, clean paper in their places.
    private func notes(covered: Bool, away: Bool) -> some View {
        let sight = pageViews.concert
        return PolkaPieceFrame(bare: sight, covered: covered, panelOpen: framePanel != nil, panelHeight: panelHeight, line: placeLine,
                               hasStrip: true, away: away, bringBack: session.tools.panels.bringBack, turned: turned) { wide in
            // In «Крупно» its own bar stands here (B-08): «К нотам», the place and «Ноты крупно | Полосы».
            PolkaLargeHeader(rhythm: session.tools.rhythm, selection: session.score.selectionModel,
                             beats: session.player.barBeats, counting: session.tools.counting, text: text) {
                switch beside.shown {
                case .phrases(let places):
                    PolkaPieceCompare.header(places, piece: details?.title ?? session.piece.title, text: text) { beside.shown = nil }
                case .labelled(let pair):
                    PolkaPieceLabelCompare.header(pair, text: text) { links?.list(pair.label) }
                case .whole:
                    PolkaWholePiece.header(piece: details?.title ?? session.piece.title, text: text) { beside.shown = nil }
                case nil:
                    PolkaPieceHeader(session: session, hiding: session.tools.hiding, landscape: wide, details: details, materials: materials,
                                     settings: settings, takes: openTakes, touches: openTouchGuide, pencil: turnPencil, back: back)
                }
            }
        } content: { layout, open in
            PolkaLanesUnder(rhythm: session.tools.rhythm, player: session.player, text: text) { session.moveSound(by: $0, inPlace: true) } notes: {
                PolkaPieceNotes(session: session, spoken: !covered && !comparing,
                                allLabelPlaces: links?.list)
                    .accessibilityHidden(sight || comparing)
                    .overlay { overNotes(sight: sight, covered: covered) }
                    .overlay {
                        if !sight, !covered, !comparing, !away { PolkaPencilHintOverNotes(phrases: session.phrases, text: text).polkaOnPage() }
                    }
            }
                // The panel in portrait leaves the system with the place.
                .modifier(PolkaPiecePlaceLineReader(session: session, layout: layout, open: open) { placeLine = $0 })
                // The notices that stay stand over the notes' foot, above the shelf and the strip.
                .overlay {
                    if !sight, !covered {
                        PolkaPieceNotices(session: session, inset: panel == .place && layout.landscape ? layout.room.width / 2 + PolkaPlacePanel.popoverReach : 0)
                            .polkaOnPage(!comparing)
                    }
                }
                // «Здесь вы работали», while the trace of the work shows and a stretch of it was touched (B-106).
                .overlay {
                    if !sight, !covered, !comparing {
                        PolkaWorkTraceCard(trace: session.tools.trace, strip: session.strip, selection: session.score.selectionModel, text: text)
                            .polkaOnPage()
                    }
                }
        } panel: { layout in
            panels(layout)
        } strip: {
            PolkaPieceFoot(session: session, links: links, popover: panel == .place && landscape != false, phrases: openPhrases) {
                panel = nil
                beside.showWhole(in: session)
            }
        } shelf: { wide in
            shelf(wide)
        } over: {
            if away { PolkaPaperHint(text: text).polkaOnPage() }
        }
        .task {
            session.tools.acts.beside = beside
            pdf.wire(session, materials)
            await session.appeared(at: links?.arrival?.walk)
        }
        .onDisappear { session.disappeared(saved: saved) }
        .onChange(of: scenePhase) { _, phase in session.scenePhaseChanged(phase) }
        .onChange(of: details?.title) { _, title in if let title { session.retitled(title) } }
        // Under a recording its screen tells it (PolkaRecordingScreen): one notice, said to VoiceOver once.
        .onChange(of: details?.told) { _, told in if let told, materials.shown == nil { session.show(told) } }
        .modifier(PolkaPanelsFollow(session: session, away: away, place: panel == .place, open: [panel != nil, labelPicker, comparing]))
        // While a panel is open the strip stays thin (kit «Весь холст в виде «Лист на пюпитре»»); sight-reading, which
        // shows no strip, closes it too, so it is thin when the screen is back.
        .onChange(of: panel != nil || comparing || pageViews.concert, initial: true) { _, open in session.strip.panel(open: open) }
        // Marking two rows of «Фразы» ends with its panel; a panel of what only the notes show brings them back.
        .onChange(of: panel) { _, open in
            if open != .phrases { marked = nil }
            if open?.standsOverPdf == false, materials.on == .pdf { materials.showNotes() }
        }
        // A take is heard and recorded in its panel: closed, nothing of it sounds on and a take being recorded is kept.
        .onChange(of: panel == .takes) { _, open in if !open { session.tools.takes.leave() } }
        // An answer is written for who reads it: its panel closed, the model stops, and no bars of an answer stay ringed.
        .onChange(of: panel == .assistant) { _, open in
            guard !open else { return }
            session.tools.assistant.desk.stop()
            PolkaPieceAssistant(session).clearShown()
        }
        .onChange(of: pageViews.settings) { _, _ in showPageView() }
        .onChange(of: colorScheme, initial: true) { _, scheme in session.tools.rhythm.falling.dark = scheme == .dark }
        .onChange(of: pageViews.concert, initial: true) { _, on in
            session.score.showConcert(on)
            showPageView()
            if on { PolkaPieceAssistant(session).clearShown() }
        }
    }

    /// Something stands over the notes: two phrases or two places of a label side by side, or the whole piece.
    private var comparing: Bool { beside.shown != nil }

    /// What stands over the notes: sight-reading's cover, two places side by side, the whole piece, else the halves' names and the
    /// menu of a labelled place's sign.
    @ViewBuilder private func overNotes(sight: Bool, covered: Bool) -> some View {
        if sight {
            PolkaSightReading(session: session).polkaOnPage()
        } else if case .phrases(let places)? = beside.shown, !covered {
            PolkaPieceCompare(session: session, places: places)
        } else if case .labelled(let pair)? = beside.shown, let links, !covered {
            PolkaPieceLabelCompare(session: session, pair: pair, catalogue: links.catalogue,
                                   choose: { beside.choose($0, of: pair, links, in: session) }, open: { beside.open($0, of: pair, links, in: session) })
        } else if beside.shown == .whole, !covered {
            PolkaPanelsReader(panels: session.tools.panels) { PolkaWholePiece(session: session, picture: beside.picture, away: $0) { beside.shown = nil } }
                .polkaOnPage()
        } else if !covered {
            PolkaPieceOverNotes(session: session).polkaOnPage()
            PolkaPieceLabelMenu(session: session, all: { links?.list($0) }, another: { openLabelPicker(true) })
        }
    }

    /// «Назвать» in the place's panel or in a row of «Фразы»: the name is asked; the place's panel goes (no popover
    /// under the dialog, E-speed-5), «Фразы» stays, to show the name given.
    private func askName(_ place: PhrasePlace) {
        if panel == .place { panel = nil }
        dialog = .name(place)
    }

    /// «Метка» on the shelf, or «Ещё метка этому месту»: «Метка приёма» opens over the shelf, in place of the
    /// place's panel there (one popover at a time), or closes; while the notes are hidden their hints have its place
    /// there, so the labels are asked in the dialog.
    private func openLabelPicker(_ open: Bool) {
        if open, session.tools.hiding.hidden { return dialog = .label }
        if open, panel == .place { panel = nil }
        labelPicker = open
    }

    /// «Найти или написать свою метку»: the dialog with the field, in place of the popover (E-speed-5).
    private func writeLabel() {
        labelPicker = false
        dialog = .label
    }

    /// «Фразы» in the open strip: its panel opens, in place of any other; the pencil's lens goes, which has the notes
    /// to itself.
    private func openPhrases() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        PolkaPencil(session).take(nil)
        panel = .phrases
    }

    /// «Показать рядом»: the two marked rows stand side by side over the notes, and the panel goes.
    private func compare(_ places: [PhrasePlace]) {
        panel = nil
        beside.shown = .phrases(places)
    }

    /// The pencil in the top bar, a tool of its capsule or its «Готово»: the pencil taken with `tool`, or put away
    /// (nil); taken, the open panel closes, so nothing but the capsule and the shelf stands round the notes.
    private func turnPencil(_ tool: PolkaPencilTool?) {
        if tool != nil { panel = nil }
        PolkaPencil(session).take(tool)
    }

    private func askTempo(_ asked: PolkaTempoDialog.Asked) {
        dialog = session.player.tempo.reading.map { .tempo(asked, $0) }
    }

    /// «Настройки» in «Ещё», over the piece as the assistant's account is; nil with no library behind the screen.
    private var settings: (() -> Void)? { assistant.map { links in { links.account(false) } } }

    /// «Записи себя» in «Ещё»: the takes' panel, in place of any other; the pencil's lens goes.
    private func openTakes() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        PolkaPencil(session).take(nil)
        panel = .takes
    }

    private func openTouchGuide() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        dialog = .touches
    }

    /// The panel the frame lays beside or under the notes: the place's only in portrait, where the kit's panel rises
    /// from the bottom; in landscape it is the shelf's popover.
    private var framePanel: Panel? {
        panel == .place && landscape != false ? nil : panel
    }

    /// The iPad turned (or the screen first laid out): the page gets the view for the new shape; the notes keep their
    /// place (the page's own `keepView`), the place chosen and the panel theirs, as this screen's state.
    private func turned(_ now: Bool) {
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
    /// row, the thin strip and the shelf as landscape lays them, the page's
    /// margin (score.css, `space.lg`) and the status bar's height where it is hidden. The app hands it over as it starts.
    static let pageRoom = ScreenPage.Room(strips: PolkaSize.topbar + PolkaSize.stripRest + PolkaSize.shelf,
                                          margin: PolkaSpace.lg, statusBar: PolkaSpace.xxl)
}
