import SwiftUI

/// The piece screen of the kit «Полка» for a piece's notes (version 2.0, stage 1; canvas B-01, B-62, B-63, B-65, P-01,
/// P-02), laid out by the piece screen's one frame (PolkaPieceFrame), which a recording's screen shares: the top bar, the
/// notes at the width the panel leaves, the whole-piece strip and the shelf. The notes' web view stays the same view
/// through a turn of the iPad: the place in the notes (the page keeps its view on a resize,
/// page-layout.ts `keepView`), the place chosen and the open panel all stay, and the page is told the view for the new
/// shape («Вид страницы»). Over the notes stands what PolkaPieceOverNotes draws, and over their foot the light notices
/// (PolkaPieceNotices: the place replaced or cleared, with the way back; the sound loading, B-14), above the strip when
/// it is open; the way back to the cursor and the pages in view are the open strip's (PolkaPieceStrip; Andrei's answer 6
/// of 21.12: no band under the notes); in sight-reading (B-27) only the notes show, under their cover. «Что делает касание» (B-70) and «Свой темп» of the speed's popover are its dialogs. A
/// recording of the piece chosen among its materials (PolkaPieceMaterials, B-10) is shown by its own screen over the notes'
/// (PolkaRecordingScreen): under it the notes' web view stays the same view in its place and nothing else of the notes'
/// screen is built (`PolkaPieceFrame.covered`), so «К нотам» takes the recording's screen away and the notes are where
/// they were, their panel open as it was (the screen's state). «Фразы» (PolkaPhrasesPanel) opens from the open strip; two
/// of its rows marked stand side by side over the notes' place (PolkaPieceCompare), with «К нотам» in the top bar the one
/// way back; the pencil's first-open line (PolkaPencilHint, B-01) stands under the pencil once for a piece. The labels
/// of приёмы (kit «Метки приёмов»; canvas T-01, T-02, T-04, T-05): «Метка приёма» is the shelf's popover and «Найти
/// или написать свою метку» a dialog here; a sign's menu stands over the notes (PolkaPieceLabelMenu); a piece opened
/// from a label arrives at its place (`links`), and two of a label's places stand side by side as two phrases do
/// (PolkaPieceLabelCompare), «К списку» the way back.
struct PolkaPieceScreen: View {
    /// The panel open: the place's (PolkaPlacePanel: a popover from the shelf's block in landscape, the panel from the
    /// bottom in portrait), the phrases', «Инструменты» (PolkaToolsPanel, B-06), the metronome's (PolkaMetronomePanel,
    /// B-44), «Ритм» (PolkaRhythmPanel, B-41) and its «Ритм места» (PolkaRhythmFacts, B-45), the takes'
    /// (PolkaTakesPanel, O-03), or a Debug build's sample panel by its title (the speed is the shelf's popover,
    /// PolkaSpeedControl).
    enum Panel: Equatable {
        case place
        /// «Фразы», from the open strip (PolkaPhrasesPanel).
        case phrases
        case tools
        case metronome
        case rhythm
        case rhythmFacts
        case takes
        case sample(String)
    }

    /// The dialog over the whole screen: «Что делает касание», «Свой темп» for the piece's tempo as read, or the
    /// name of an own phrase or part asked («Назвать»), or «Найти или написать свою метку» for the chosen place.
    enum Dialog {
        case touches
        case ownTempo(TempoReading)
        case name(PhrasePlace)
        case label
    }

    @StateObject private var session: PolkaPieceSession
    @StateObject private var materials: PolkaPieceMaterials
    @ObservedObject private var pageViews = PageViewModel.shared
    let details: PolkaPieceDetails?
    /// The labels across the library and the ways out of the piece they give; nil with no library behind the screen.
    let links: PolkaLabelLinks?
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
    @State private var dialog: Dialog?
    /// The rows of «Фразы» marked to stand side by side; nil while none are being marked.
    @State private var marked: [PhrasePlace]?
    /// The two phrases or parts shown side by side over the notes (PolkaPieceCompare); nil while the notes show.
    @State private var compared: [PhrasePlace]?
    /// «Метка приёма» of the chosen place is open (the shelf's popover).
    @State private var labelPicker = false
    /// The two places of a label shown side by side over the notes (PolkaPieceLabelCompare); nil while the notes show.
    @State private var pair: PolkaLabelPair?
    @State private var landscape: Bool?
    /// The piece's materials have been read once, as the notes landed.
    @State private var materialsRead = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    init(piece: OpenPiece, panel: String? = nil, details: PolkaPieceDetails? = nil, links: PolkaLabelLinks? = nil,
         landing: String? = nil, landed: @escaping () -> Void = {}, saved: @escaping @MainActor (URL) -> Void,
         back: @escaping () -> Void) {
        _session = StateObject(wrappedValue: PolkaPieceSession(piece: piece, catalogue: links?.catalogue))
        _materials = StateObject(wrappedValue: PolkaPieceMaterials(piece: piece))
        _panel = State(initialValue: panel.map(Panel.sample))
        if case .pair(let pair)? = links?.arrival { _pair = State(initialValue: pair) }
        self.details = details
        self.links = links
        self.landing = landing
        self.landed = landed
        self.saved = saved
        self.back = back
    }

    private var text: UIText { session.text }

    var body: some View {
        let recording = materials.shown
        ZStack {
            // Under a recording only the notes' own view is built (`PolkaPieceFrame.covered`): it keeps its place, and
            // no control of the notes' screen is left under the recording's.
            notes(covered: recording != nil)
                .allowsHitTesting(recording == nil)
            if let recording {
                PolkaRecordingScreen(piece: session.piece, original: recording, details: details, materials: materials,
                                     back: materials.showNotes)
                    .id(recording)
            }
        }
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
        .onChange(of: recording) { _, shown in session.coverNotes(shown != nil) }
    }

    /// The notes' screen in the piece screen's frame; `covered` by a recording's, the notes alone, with nothing over them.
    private func notes(covered: Bool) -> some View {
        let sight = pageViews.concert
        return PolkaPieceFrame(bare: sight, covered: covered, panelOpen: framePanel != nil, panelHeight: panelHeight, line: placeLine,
                               hasStrip: true, turned: turned) { wide in
            // In «Крупно» its own bar stands here (B-08): «К нотам», the place and «Ноты крупно | Полосы».
            PolkaLargeHeader(rhythm: session.tools.rhythm, selection: session.score.selectionModel, text: text) {
                if let compared {
                    PolkaPieceCompare.header(compared, piece: details?.title ?? session.piece.title, text: text) { self.compared = nil }
                } else if let pair {
                    PolkaPieceLabelCompare.header(pair, text: text) { links?.list(pair.label) }
                } else {
                    PolkaPieceHeader(session: session, hiding: session.tools.hiding, landscape: wide, details: details, materials: materials,
                                     touches: openTouchGuide, pencil: turnPencil, back: back)
                }
            }
        } content: { layout, open in
            PolkaLanesOver(rhythm: session.tools.rhythm, text: text) {
                PolkaPieceNotes(session: session, dark: colorScheme == .dark, spoken: !covered && !comparing,
                                allLabelPlaces: links?.list)
                    .accessibilityHidden(sight || comparing)
                    .overlay { overNotes(sight: sight, covered: covered) }
                    .overlay {
                        if !sight, !covered, !comparing { PolkaPencilHintOverNotes(phrases: session.phrases, text: text) }
                    }
            }
                // The high panel leaves the system with the place.
                .modifier(PolkaPiecePlaceLineReader(session: session, active: !layout.landscape && open && panelHeight == .high,
                                                    notesHeight: layout.room.height - layout.height) { placeLine = $0 })
                // The notices stand over the notes' foot, above the shelf and the strip.
                .overlay {
                    if !sight, !covered {
                        PolkaPieceNotices(session: session, inset: panel == .place && layout.landscape ? PolkaPlacePanel.popoverReach : 0)
                    }
                }
        } panel: { layout in
            if let panel = framePanel { panelView(panel, layout: layout) }
        } strip: {
            PolkaPieceStrip(session: session, links: links, phrases: openPhrases)
        } shelf: { wide in
            PolkaPieceShelf(session: session, landscape: wide,
                            placePanel: Binding(get: { panel == .place }, set: { open in
                                if open { panel = .place } else if panel == .place { panel = nil }
                            }),
                            labelPicker: Binding(get: { labelPicker }, set: openLabelPicker),
                            panel: $panel, enterOwn: enterOwnTempo, name: askName, writeLabel: writeLabel)
        } over: {
            dialogView
        }
        .task { await session.appeared(at: links?.arrival?.walk) }
        .onDisappear { session.disappeared(saved: saved) }
        .onChange(of: scenePhase) { _, phase in session.scenePhaseChanged(phase) }
        .onChange(of: details?.title) { _, title in if let title { session.retitled(title) } }
        // Under a recording its screen tells it (PolkaRecordingScreen): one notice, said to VoiceOver once.
        .onChange(of: details?.told) { _, told in if let told, materials.shown == nil { session.show(told) } }
        // The place's edges show their handles only while its panel is open (kit «Лист на пюпитре»).
        .onChange(of: panel == .place, initial: true) { _, open in session.score.placeHandles = open }
        // While a panel is open the strip stays thin (kit «Весь холст в виде «Лист на пюпитре»»); sight-reading, which
        // shows no strip, closes it too, so it is thin when the screen is back.
        .onChange(of: panel != nil || comparing || pageViews.concert, initial: true) { _, open in session.strip.panel(open: open) }
        // Marking two rows of «Фразы» ends with its panel.
        .onChange(of: panel) { _, open in if open != .phrases { marked = nil } }
        // A take is heard and recorded in its panel: closed, nothing of it sounds on and a take being recorded is kept.
        .onChange(of: panel == .takes) { _, open in if !open { session.tools.takes.leave() } }
        .onChange(of: pageViews.settings) { _, _ in showPageView() }
        .onChange(of: colorScheme, initial: true) { _, scheme in session.tools.rhythm.dark = scheme == .dark }
        .onChange(of: pageViews.concert, initial: true) { _, on in
            session.score.showConcert(on)
            showPageView()
        }
    }

    /// Two places stand side by side over the notes: two phrases, or two places of a label.
    private var comparing: Bool { compared != nil || pair != nil }

    /// What stands over the notes: sight-reading's cover, two places side by side, else the halves' names and the
    /// menu of a labelled place's sign.
    @ViewBuilder private func overNotes(sight: Bool, covered: Bool) -> some View {
        if sight {
            PolkaSightReading(session: session)
        } else if let compared, !covered {
            PolkaPieceCompare(session: session, places: compared, dark: colorScheme == .dark)
        } else if let pair, let links, !covered {
            PolkaPieceLabelCompare(session: session, pair: pair, catalogue: links.catalogue, dark: colorScheme == .dark,
                                   choose: { choosePaired($0, of: pair, links) }, open: { openPaired($0, of: pair, links) })
        } else if !covered {
            PolkaPieceOverNotes(session: session)
            PolkaPieceLabelMenu(session: session, all: { links?.list($0) }, another: { openLabelPicker(true) })
        }
    }

    @ViewBuilder private var dialogView: some View {
        switch dialog {
        case .touches:
            PolkaTouchGuide(text: text) { dialog = nil }
        case .ownTempo(let reading):
            PolkaOwnTempo(reading: reading, text: text, set: { session.player.tempo.percent = $0 }, close: { dialog = nil })
        case .name(let place):
            PolkaNameDialog(title: text.format(place.part == nil ? "polkaPiece.name.phrase" : "polkaPiece.name.part", place.number),
                            placeholder: text["polkaPiece.name.field"], action: text["polkaPiece.name"], text: text,
                            line: text["polkaPiece.name.line"], initial: place.name, mayBeEmpty: true,
                            save: { session.phrases.name(place, $0) }, close: { dialog = nil })
        case .label:
            if let catalogue = links?.catalogue {
                PolkaPieceLabelWriting(session: session, catalogue: catalogue) { dialog = nil }
            }
        case nil:
            EmptyView()
        }
    }

    /// «Назвать» in the place's panel or in a row of «Фразы»: the name is asked; the place's panel goes (no popover
    /// under the dialog, E-speed-5), «Фразы» stays, to show the name given.
    private func askName(_ place: PhrasePlace) {
        if panel == .place { panel = nil }
        dialog = .name(place)
    }

    /// «Метка» on the shelf, or «Ещё метка этому месту»: «Метка приёма» opens over the shelf, in place of the
    /// place's panel there (one popover at a time), or closes.
    private func openLabelPicker(_ open: Bool) {
        if open, panel == .place { panel = nil }
        labelPicker = open
    }

    /// «Найти или написать свою метку»: the dialog with the field, in place of the popover (E-speed-5).
    private func writeLabel() {
        labelPicker = false
        dialog = .label
    }

    /// A place of the pair touched: in this piece it becomes the screen's place, as a place a label's walk comes to;
    /// a place of another piece opens that piece with the same two side by side.
    private func choosePaired(_ index: Int, of pair: PolkaLabelPair, _ links: PolkaLabelLinks) {
        var chosen = pair
        chosen.chosen = index
        guard links.catalogue.file(of: pair.places[index].project) == session.piece.file else { return links.open(.pair(chosen)) }
        self.pair = chosen
        Task { await session.labels.arrive(at: chosen.walk) }
    }

    /// «Открыть в пьесе» of a place of the pair: the notes show again at it, here or in its own piece.
    private func openPaired(_ index: Int, of pair: PolkaLabelPair, _ links: PolkaLabelLinks) {
        var chosen = pair
        chosen.chosen = index
        guard links.catalogue.file(of: pair.places[index].project) == session.piece.file else { return links.open(.walk(chosen.walk)) }
        self.pair = nil
        Task { await session.labels.arrive(at: chosen.walk) }
    }

    /// «Фразы» in the open strip: its panel opens, in place of any other; the pencil's lens goes, which has the notes
    /// to itself.
    private func openPhrases() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        session.phrases.setPencil(false)
        panel = .phrases
    }

    /// «Показать рядом»: the two marked rows stand side by side over the notes, and the panel goes.
    private func compare(_ places: [PhrasePlace]) {
        panel = nil
        compared = places
    }

    /// The pencil in the top bar, or «Готово» in its capsule: its lens on or off; on, the open panel closes, so
    /// nothing but the capsule and the shelf stands round the notes.
    private func turnPencil(_ on: Bool) {
        if on { panel = nil }
        session.phrases.setPencil(on)
    }

    private func enterOwnTempo() {
        dialog = session.player.tempo.reading.map(Dialog.ownTempo)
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

    @ViewBuilder private func panelView(_ open: Panel, layout: PolkaPiecePanelLayout) -> some View {
        switch open {
        case .place:
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.place.panel"], icon: nil, text: text,
                                close: { panel = nil }, resize: { panelHeight = $0 }) {
                PolkaPlacePanel(session: session, popover: false, name: askName) { self.panel = .metronome }
            }
        case .tools:
            PolkaToolsPanel(session: session, layout: layout, close: { panel = nil }, resize: { panelHeight = $0 }) { open in
                if open == .takes { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
                panel = open
            }
        case .metronome:
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.metronome"], icon: .metro, text: text,
                                close: { panel = nil }, resize: { panelHeight = $0 }) {
                PolkaMetronomePanel(text: text)
            }
        case .phrases:
            PolkaPhrasesPanelHost(session: session, selection: session.score.selectionModel, layout: layout, marked: $marked,
                                  dark: colorScheme == .dark, name: askName, pencil: { turnPencil(true) }, show: compare,
                                  close: { panel = nil }, resize: { panelHeight = $0 })
        case .rhythm:
            PolkaRhythmPanel(session: session, layout: layout, close: { panel = nil }, resize: { panelHeight = $0 }) {
                panel = .rhythmFacts
            }
        case .rhythmFacts:
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.rhythm.facts.title"], icon: .rhythm,
                                place: session.score.selectionModel.selection.map { session.panelPlace($0) }, text: text,
                                close: { panel = nil }, resize: { panelHeight = $0 }) {
                PolkaRhythmFacts(findings: session.tools.findings, selection: session.score.selectionModel, soundWaits: session.soundWaits,
                                 text: text)
            }
        case .takes:
            PolkaTakesPanel(session: session, layout: layout, close: { panel = nil }, resize: { panelHeight = $0 })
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
