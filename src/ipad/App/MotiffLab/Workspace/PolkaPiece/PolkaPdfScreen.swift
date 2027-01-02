import SwiftUI

/// The piece screen of the kit «Полка» for a piece that is only a PDF (kit rules, «Полка „Место в центре“, PDF и скрытие
/// панелей»; canvas PS-09, PS-14, PS-16, PS-17): the pages, white in both themes, between the top bar and the strip of pages, over the
/// shelf without what needs a sound (PolkaPdfShelf). Laid out by the piece screen's one frame (PolkaPieceFrame); a touch
/// of a page puts the panels away and the pages take the whole screen. Its state is its session's (PolkaPdfSession), the
/// reading of its notes the library's (PolkaPdfNotes), and what of the piece is on the screen its materials': a recording added to
/// the piece shows over the pages, as over the notes.
struct PolkaPdfScreen: View {
    /// The panels the screen opens.
    private enum Panel { case metronome, notes, tools, materials }

    @StateObject private var session: PolkaPdfSession
    @StateObject private var materials: PolkaPieceMaterials
    /// The reading of its notes; nil where they could not be kept.
    let notes: PolkaPdfNotes?
    let details: PolkaPieceDetails?
    /// A recording just added to the piece, shown first, or what is told of the piece opened again; `landed` then says that it is.
    let landing: PolkaPieceLanding?
    let landed: () -> Void
    /// Opens «Настройки» over the piece.
    let settings: () -> Void
    let saved: @MainActor (URL) -> Void
    let back: () -> Void
    /// The panel open.
    @State private var panel: Panel?
    /// «Распознать ноты со скана» stands over the screen: what the check says of the PDF.
    @State private var sending: PdfCheck?
    /// Which cards of «Инструменты» are open; their panel observes it.
    @State private var cards = PolkaToolCards()
    @ObservedObject private var pageViews = PageViewModel.shared

    init(piece: OpenPiece, notes: PolkaPdfNotes?, details: PolkaPieceDetails? = nil, landing: PolkaPieceLanding? = nil,
         landed: @escaping () -> Void = {}, settings: @escaping () -> Void, saved: @escaping @MainActor (URL) -> Void, back: @escaping () -> Void) {
        _session = StateObject(wrappedValue: PolkaPdfSession(piece: piece))
        _materials = StateObject(wrappedValue: PolkaPieceMaterials(piece: piece, reading: notes?.reading))
        self.notes = notes
        self.details = details
        self.landing = landing
        self.landed = landed
        self.settings = settings
        self.saved = saved
        self.back = back
    }

    var body: some View {
        let covered = materials.shown != nil
        ZStack {
            pages(covered: covered).allowsHitTesting(!covered)
            if let recording = materials.shown {
                PolkaRecordingScreen(piece: session.piece, original: recording, details: details, materials: materials, back: back)
                    .id(recording)
            }
            if let sending, let notes {
                PolkaScanSendDialog(reading: notes.reading, check: sending, name: materials.sources.first { $0.kind != .recording }.map(materials.name(of:)) ?? "",
                                    photos: materials.sources.contains { $0.kind == .photos }, text: session.text,
                                    sent: {
                                        self.sending = nil
                                        panel = .notes
                                    }, close: { self.sending = nil })
            }
        }
        .modifier(PolkaPdfNotesFollow(session: session, notes: notes, asking: panel == .notes, panelOpen: sending != nil || (panel != nil && panel != .notes), covered: covered))
        .modifier(PolkaSoundsUnderLibrary(source: session))
        .modifier(PolkaSightUncovers(materials: materials))
        .onDisappear { [id = session.piece.id, reading = notes?.reading] in session.disappeared(saved: saved) { reading?.left(id) } }
        // The recording's screen tells it while it is on.
        .onChange(of: details?.told) { _, told in if let told, materials.shown == nil { session.told.show(told) } }
        // One sound at a time, and only of what is on the screen.
        .onChange(of: covered) { _, covered in if covered { Metronome.shared.stop() } }
        // A take being recorded goes on whatever panel opens or closes, not in sight-reading, where nothing shows it; one that is heard stops with
        // the tools, as over the notes (PolkaToolsGoOn).
        .onChange(of: Self.recordingGoesOn(covered: covered, sightReading: pageViews.concert)) { _, on in if !on { session.takes?.leave() } }
        .onChange(of: panel == .tools) { _, listed in if !listed { session.takes?.stopPlaying() } }
        .onAppear {
            if let notes { materials.opensRead = { notes.show(true) } }
            if let takes = session.takes { cards.follow(takes) }
        }
        .task(id: landing) {
            await materials.read()
            guard let landing, !Task.isCancelled else { return }
            switch landing {
            case .recording(let added): materials.show(recording: added)
            case .again(_, let told): session.told.show(told)
            case .notesOfPdf: return
            }
            landed()
        }
    }

    private func pages(covered: Bool) -> some View {
        PolkaPdfFrame(session: session, covered: covered, panelOpen: panel != nil, takesOpen: panel == .tools, openTakes: openTakes, leavePanel: { panel = nil }) { room in
            PolkaPdfHeader(session: session, room: room, details: details, materials: materials, asking: panel == .notes,
                           ask: ask, settings: settings, leavePanel: { panel = nil }, back: back)
        } panel: { layout in
            panel(layout)
        } shelf: {
            PolkaPdfShelf(session: session, pdf: session.pdf, metronomeOpen: panel == .metronome, toolsOpen: panel == .tools,
                          metronome: { toggle(.metronome) }, tools: { toggle(.tools) })
        }
        .environment(\.polkaOpensMaterials) { toggle(.materials) }
        .environment(\.polkaSendsScan, notes == nil ? nil : askToSend)
    }

    @ViewBuilder private func panel(_ layout: PolkaPiecePanelLayout) -> some View {
        let text = session.text
        if panel == .notes, let notes {
            PolkaPdfNotesPanel(reading: notes.reading, layout: layout, text: text, send: askToSend, close: { panel = nil }).polkaPanelLeft(Panel.notes)
        } else if panel == .tools, let takes = session.takes {
            PolkaPdfToolsPanel(reading: notes?.reading, takes: takes, cards: cards, layout: layout, text: text, close: { panel = nil },
                               recognise: ask)
                .polkaPanelLeft(Panel.tools)
        } else if panel == .materials {
            PolkaMaterialsPanel(materials: materials, layout: layout, close: { panel = nil }).polkaPanelLeft(Panel.materials)
        } else {
            PolkaPdfMetronomePanel(layout: layout, text: text, close: { panel = nil }).polkaPanelLeft(Panel.metronome)
        }
    }

    /// «Распознать»: of a scan what will be sent is asked about at once (B-77); of any other PDF its panel opens, or closes, and there what
    /// the iPad reads itself comes first.
    private func ask() {
        if panel != .notes, let check = notes?.reading.toSend, !check.isReadable, notes?.reading.trouble(session.text) == nil { askToSend() } else { toggle(.notes) }
    }

    private func askToSend() {
        guard let check = notes?.reading.toSend else { return }
        if panel == .notes { panel = nil }
        sending = check
    }

    /// The plaque's name: the card of «Записать себя».
    private func openTakes() {
        session.panels.bringBack()
        cards.show(.takes)
        panel = .tools
    }

    /// Whether a take being recorded goes on: nothing is over the pages, and its plaque can show.
    nonisolated static func recordingGoesOn(covered: Bool, sightReading: Bool) -> Bool { !covered && !sightReading }

    /// A panel opens in place of the other, or closes.
    private func toggle(_ pressed: Panel) {
        if panel != pressed { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        panel = panel == pressed ? nil : pressed
    }
}

/// A PDF's pages in the piece screens' one frame, of a piece that is only a PDF and over the notes of one that has both
/// (PolkaPiecePdfScreen): the pages take the whole screen while the panels are away, their strip stands over the shelf.
struct PolkaPdfFrame<Header: View, Panel: View, Shelf: View>: View {
    let session: PolkaPdfSession
    /// A recording of the piece stands over the pages: they keep their place, and nothing of the screen round them is built.
    var covered = false
    let panelOpen: Bool
    var panelBehind = false
    /// «Инструменты» is open: the card of the takes shows the one being recorded itself.
    var takesOpen = false
    var openTakes: () -> Void = {}
    /// Back to the pages from the panel's window: it is closed, or kept behind them (`panelBehind`).
    let leavePanel: () -> Void
    @ViewBuilder let header: (PolkaPdfRoom) -> Header
    @ViewBuilder let panel: (PolkaPiecePanelLayout) -> Panel
    @ViewBuilder let shelf: () -> Shelf
    @State private var width = CGFloat.infinity
    /// The height of sight-reading's numbers, as the text's size makes them.
    @State private var sightNumber = PolkaPdfMeasure.sightNumber
    @ObservedObject private var pageViews = PageViewModel.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        PolkaPanelsReader(panels: session.panels) { hidden in
            // Sight-reading takes the whole screen as the pages do without the panels, which are back after it; its slider and
            // numbers lie on no page.
            let sight = pageViews.concert && enabled, away = hidden || sight
            PolkaTakePlaqueReader(takes: session.takes, away: away, listed: takesOpen, text: session.text, open: openTakes) { plaque in
                PolkaPieceFrame(covered: covered, panelOpen: panelOpen, panelBehind: panelBehind, leave: leavePanel, hasStrip: true, away: away,
                                notes: session.contents.open ? nil : PolkaCarriedPdf(session.pdf), fills: true,
                                clear: sight ? PolkaPdfSightReading.clear(number: sightNumber) : EdgeInsets(), bringBack: session.panels.bringBack, plaque: plaque,
                                hand: sight ? nil : AnyView(PolkaPdfHand(session: session))) { landscape in
                    header(PolkaPdfRoom(landscape: landscape, narrow: PdfViewSettings.narrow(width)))
                } content: { layout, beside in
                    PolkaPdfSheet(session: session, pdf: session.pdf, contents: session.contents, layout: layout, away: away, covered: covered, beside: beside, sight: sight,
                                  window: layout.covers(panel: panelOpen && !panelBehind && !away))
                        .accessibilityHidden(covered)
                } panel: { layout in
                    panel(layout)
                } strip: {
                    PolkaPdfFoot(session: session, away: away)
                } shelf: {
                    shelf()
                } over: {
                    if sight {
                        PolkaPdfSightReading(session: session, pdf: session.pdf, numberHeight: $sightNumber).polkaOnPage()
                    } else if away {
                        PolkaAwayFoot(text: session.text, pencil: session.stylus.panel, counting: session.notes?.tools.counting ?? .nothing) {
                            if let notes = session.notes { PolkaPieceTells(session: notes, openNotes: session.openNotes) } else { PolkaPdfTells(session: session) }
                        }
                        .polkaOnPage()
                    }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            // Over the notes their own screen says it (PolkaPanelsFollow).
            .onChange(of: hidden) { _, away in
                guard session.notes == nil else { return }
                UIAccessibility.post(notification: .announcement, argument: session.text[PolkaPanelsFollow.said(away: away)])
            }
        }
        .task { await session.appeared() }
        .onDisappear {
            session.contents.close()
            session.stylus.away = true
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { session.pdf.keepView() }
            if phase == .background { session.takes?.leave() }
        }
    }
}

/// The screen's shape as a PDF's «Ещё» chooses for it, and whether it is too narrow for two pages.
struct PolkaPdfRoom: Equatable {
    let landscape: Bool
    let narrow: Bool
}

/// The top bar of a PDF's screen (canvas B-75, PS-09, PS-12, PD-15): the way back, «PDF | Ноты» or «PDF | Распознать»
/// (PolkaSourcePair), the title as the library has it, the pencil, lit while a finger draws (its tools
/// stand over the map, PolkaPdfFoot), and «Ещё» (PolkaPdfMore).
struct PolkaPdfHeader: View {
    let session: PolkaPdfSession
    let room: PolkaPdfRoom
    let details: PolkaPieceDetails?
    @ObservedObject var materials: PolkaPieceMaterials
    /// «Распознать ноты» is open, and what opens or closes it.
    let asking: Bool
    let ask: () -> Void
    /// Opens «Настройки»; nil where they cannot be shown.
    let settings: (() -> Void)?
    /// Opens «Записи себя», in the notes.
    let takes: (() -> Void)?
    /// Closes the panel, or keeps it behind the pages: the pencil is for them.
    let leavePanel: () -> Void
    let back: () -> Void
    /// Observed for the pencil's drawing tools.
    @ObservedObject private var pen: PdfPen

    init(session: PolkaPdfSession, room: PolkaPdfRoom, details: PolkaPieceDetails?, materials: PolkaPieceMaterials, asking: Bool = false,
         ask: @escaping () -> Void = {}, settings: (() -> Void)?, takes: (() -> Void)? = nil, leavePanel: @escaping () -> Void = {}, back: @escaping () -> Void) {
        self.session = session
        self.room = room
        self.details = details
        self.materials = materials
        self.asking = asking
        self.ask = ask
        self.settings = settings
        self.takes = takes
        self.leavePanel = leavePanel
        self.back = back
        pen = session.stylus.writes
    }

    var body: some View {
        let text = session.text, tool = session.pencil
        PolkaPieceTopBar(title: details?.title ?? session.piece.title, composer: details?.composer,
                         pair: materials.paired ? PolkaSourcePair(materials: materials, asking: asking, ask: ask) : nil,
                         way: .library(PolkaAction(title: text["polkaPiece.library"], perform: back))) {
            PolkaReadOnlySign(piece: session.piece, text: text)
            // The places of «Закладки» and the eye on the notes.
            PolkaBookmarksPlace(text: text)
            PolkaBarPlace()
            if session.piece.readOnly {
                PolkaReadOnlySign(piece: session.piece, text: text, inPencilPlace: true)
            } else {
                PolkaPencilButton(text: text, name: "polkaPiece.pencil.open.pdf", on: tool != nil) {
                    if tool == nil { leavePanel() }
                    session.turnPencil(tool == nil)
                }
            }
            PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                PolkaPdfMore(session: session, room: room, details: details?.open, settings: settings, takes: takes, close: close)
            }
        }
    }
}

/// The pages, or why they cannot be shown. For VoiceOver they are one element that says which are in view, with what the
/// gestures do as its actions (kit rules, «Скрыть панели»): PDFKit's own reads the marks of printed notes as letters.
private struct PolkaPdfSheet: View {
    let session: PolkaPdfSession
    @ObservedObject var pdf: PdfController
    @ObservedObject var contents: PolkaPdfContents
    let layout: PolkaPiecePanelLayout
    let away: Bool
    let covered: Bool
    /// A panel stands beside the pages.
    let beside: Bool
    /// Sight-reading: its cover has every touch and the pages' element for VoiceOver.
    let sight: Bool
    /// A panel stands over the pages as a window.
    let window: Bool
    @ObservedObject private var view = PdfViewModel.shared
    /// Off while the library or another piece stands over the screen: the keys and the stylus are not the pages' then.
    @Environment(\.isEnabled) private var enabled
    /// The white at the side of every page of a document (`PdfWhites`), read once its pages stand upright: there a panel leaves
    /// them less than their width.
    @State private var white: (of: ObjectIdentifier, share: CGFloat)?

    /// How the pages show in the room: beside a panel the first of the two; in sight-reading turned, whatever was chosen, as
    /// a tap or a swipe turns them there.
    private var shown: PageViewSettings.Shown {
        var shown = view.settings.shown(landscape: layout.landscape, alone: PdfViewSettings.narrow(layout.room.width) || beside || pdf.pageCount < 2)
        if sight { shown.turning = .pages }
        return shown
    }

    /// The white that may go past the room's edges; none with the iPad on its side, nor with marks written on the pages.
    private func spare(of document: ObjectIdentifier) -> CGFloat {
        guard !layout.landscape, pdf.strokes.isEmpty, let white, white.of == document else { return 0 }
        return white.share
    }

    var body: some View {
        ZStack {
            PolkaColor.paper
            if let document = pdf.document {
                PdfPages(document: document, shown: shown, enlarged: sight ? 1 : view.settings.enlarged, beside: beside,
                         white: spare(of: ObjectIdentifier(document)), controller: pdf, away: away, covered: covered || !enabled,
                         touched: session.paperTouched)
                    .accessibilityHidden(true)
                    .task(id: layout.landscape ? nil : ObjectIdentifier(document), priority: .utility) {
                        guard !layout.landscape, white?.of != ObjectIdentifier(document), let pictures = PdfPictures(document) else { return }
                        let read = await pictures.whites()
                        if !Task.isCancelled { white = (ObjectIdentifier(document), read) }
                    }
                if contents.open {
                    PolkaPdfAllPages(session: session, pdf: pdf)
                } else if !sight {
                    spoken
                    PolkaScrollStrip(watch: session.sheet.scrolling)
                    if !covered { PolkaStylusOver(text: session.text, stylus: session.stylus, pen: session.stylus.writes) }
                }
            } else if let problem = pdf.problem {
                PolkaMissingLine(words: problem, alignment: .center).padding(PolkaSpace.xl)
            }
        }
        // Neither the stylus nor its keys and gestures act on pages that are not in view (E-stylus-15), nor while they are read at sight.
        .onChange(of: covered || !enabled || sight || window || contents.open, initial: true) { _, away in session.stylus.away = away }
    }

    private var spoken: some View {
        let text = session.text
        return Color.clear
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(text["polkaPdf.sheet"])
            .accessibilityValue(PolkaPdfShelf.spoken(pdf, text))
            .accessibilityIdentifier("ml-pdf")
            .accessibilityActions {
                if away { Button(text["polkaPiece.panels.show"], action: session.panels.bringBack) }
                Button(text["pageView.next"]) { session.turn(forward: true) }
                Button(text["pageView.previous"]) { session.turn(forward: false) }
                if !away { Button(text["polkaPiece.panels.hide"], action: session.panels.hide) }
            }
    }
}
