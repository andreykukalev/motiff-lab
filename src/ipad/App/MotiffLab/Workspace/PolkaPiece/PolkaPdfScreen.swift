import SwiftUI

/// The piece screen of the kit «Полка» for a piece that is only a PDF (kit rules, «Полка „Место в центре“, PDF и скрытие
/// панелей»; canvas PS-09, PS-14, PS-16, PS-17): the pages, white in both themes, between the top bar and the strip of pages, over the
/// shelf without what needs a sound (PolkaPdfShelf). Laid out by the piece screen's one frame (PolkaPieceFrame); a touch
/// of a page puts the panels away and the pages take the whole screen. Its state is its session's (PolkaPdfSession), and
/// the reading of its notes the library's (PolkaPdfNotes).
struct PolkaPdfScreen: View {
    /// The panels the screen opens.
    private enum Panel { case metronome, notes }

    @StateObject private var session: PolkaPdfSession
    /// The reading of its notes; nil where they could not be kept.
    let notes: PolkaPdfNotes?
    let details: PolkaPieceDetails?
    /// Opens «Настройки» over the piece.
    let settings: () -> Void
    let saved: @MainActor (URL) -> Void
    let back: () -> Void
    /// The panel open.
    @State private var panel: Panel?

    init(piece: OpenPiece, notes: PolkaPdfNotes?, details: PolkaPieceDetails? = nil, settings: @escaping () -> Void,
         saved: @escaping @MainActor (URL) -> Void, back: @escaping () -> Void) {
        _session = StateObject(wrappedValue: PolkaPdfSession(piece: piece))
        self.notes = notes
        self.details = details
        self.settings = settings
        self.saved = saved
        self.back = back
    }

    var body: some View {
        PolkaPdfFrame(session: session, panelOpen: panel != nil, leavePanel: { panel = nil }) { room in
            PolkaPdfHeader(session: session, room: room, details: details, notes: notes, getNotes: { show(.notes) }, settings: settings, back: back)
        } panel: { layout in
            if panel == .notes, let notes {
                PolkaPdfNotesPanel(reading: notes.reading, layout: layout, text: session.text, close: { panel = nil })
            } else {
                PolkaPdfMetronomePanel(layout: layout, text: session.text, close: { panel = nil })
            }
        } shelf: {
            PolkaPdfShelf(session: session, pdf: session.pdf) { if panel == .metronome { panel = nil } else { show(.metronome) } }
        }
        .modifier(PolkaPdfNotesFollow(session: session, notes: notes, panelOpen: panel != nil))
        .onDisappear { [id = session.piece.id, reading = notes?.reading] in session.disappeared(saved: saved) { reading?.left(id) } }
        .onChange(of: details?.told) { _, told in if let told { session.told.show(told) } }
    }

    private func show(_ panel: Panel) {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        self.panel = panel
    }
}

/// A PDF's pages in the piece screens' one frame, of a piece that is only a PDF and over the notes of one that has both
/// (PolkaPiecePdfScreen): the pages take the whole screen while the panels are away, their strip stands over the shelf.
struct PolkaPdfFrame<Header: View, Panel: View, Shelf: View>: View {
    let session: PolkaPdfSession
    let panelOpen: Bool
    var panelBehind = false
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

    var body: some View {
        PolkaPanelsReader(panels: session.panels) { hidden in
            // Sight-reading takes the whole screen as the pages do without the panels, which are back after it; its slider and
            // numbers lie on no page.
            let sight = pageViews.concert, away = hidden || sight
            PolkaPieceFrame(panelOpen: panelOpen, panelBehind: panelBehind,
                            leave: PolkaAction(title: session.text["polkaPdf.toPages"], perform: leavePanel), hasStrip: true, away: away, fills: true,
                            clear: sight ? PolkaPdfSightReading.clear(number: sightNumber) : EdgeInsets(), bringBack: session.panels.bringBack) { landscape in
                header(PolkaPdfRoom(landscape: landscape, narrow: PdfViewSettings.narrow(width)))
            } content: { layout, beside in
                PolkaPdfSheet(session: session, pdf: session.pdf, contents: session.contents, layout: layout, away: away, beside: beside && !away, sight: sight)
            } panel: { layout in
                panel(layout)
            } strip: {
                PolkaPdfStrip(session: session, pdf: session.pdf).overlay(alignment: .bottom) {
                    // What is told stands on the line as over the notes (E-notice-2).
                    if let notes = session.notes {
                        PolkaPieceLine(session: notes, under: .pdf, openNotes: session.openNotes)
                    } else if !away {
                        PolkaOnLine { PolkaPdfTells(session: session) }
                    }
                }
            } shelf: {
                shelf()
            } over: {
                if sight {
                    PolkaPdfSightReading(session: session, pdf: session.pdf, numberHeight: $sightNumber).polkaOnPage()
                } else if away {
                    PolkaAwayFoot(text: session.text, takes: session.notes?.tools.takes) {
                        if let notes = session.notes { PolkaPieceTells(session: notes, openNotes: session.openNotes) } else { PolkaPdfTells(session: session) }
                    }
                    .polkaOnPage()
                    if let counting = session.notes?.tools.counting { PolkaPdfCount(counting: counting).polkaOnPage() }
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
        .onDisappear(perform: session.contents.close)
        .onChange(of: scenePhase) { _, phase in if phase != .active { session.pdf.keepView() } }
    }
}

/// The count before the notes' sound while the pages take the whole screen, over the top bar's place too: at the top, as
/// in that bar (brief 4.2.16: the count is seen with the panels away). A touch goes through it to the pages.
private struct PolkaPdfCount: View {
    let counting: PolkaCounting

    var body: some View {
        PolkaCountCover(notes: counting.notes, take: counting.take)
            .frame(maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
    }
}

/// The screen's shape as a PDF's «Ещё» chooses for it, and whether it is too narrow for two pages.
struct PolkaPdfRoom: Equatable {
    let landscape: Bool
    let narrow: Bool
}

/// The top bar of a PDF's screen (canvas PS-09, PS-12): the way back, the title as the library has it, «PDF | Ноты» where
/// the piece has notes too (`materials`), and «Ещё» (PolkaPdfMore). The pencil comes with phrases and marks on a PDF.
struct PolkaPdfHeader: View {
    let session: PolkaPdfSession
    let room: PolkaPdfRoom
    let details: PolkaPieceDetails?
    var materials: PolkaPieceMaterials?
    /// The reading of its notes, for a piece that is only a PDF: how far it is stands in the switch's place; and
    /// «Получить ноты» of «Ещё».
    var notes: PolkaPdfNotes?
    var getNotes: () -> Void = {}
    /// The count before the notes' sound, seen here too.
    var counting: PolkaCounting?
    /// Opens «Настройки»; nil where they cannot be shown.
    let settings: (() -> Void)?
    /// Opens «Записи себя», with the notes'.
    var takes: (() -> Void)?
    let back: () -> Void

    var body: some View {
        let text = session.text
        PolkaPieceTopBar(title: details?.title ?? session.piece.title, counting: counting,
                         back: PolkaAction(title: text["polkaPiece.library"], perform: back)) {
            if let materials { PolkaSourceSwitch(materials: materials) }
            if let notes { PolkaPdfNotesSwitch(reading: notes.reading, text: text, narrow: room.narrow, showNotes: { notes.show(true) }) }
            PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                PolkaPdfMore(session: session, room: room, materials: materials, getNotes: notes?.reading.mayAsk == true ? getNotes : nil,
                             details: details?.open, settings: settings, takes: takes, close: close)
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
    /// A panel stands beside the pages.
    let beside: Bool
    /// Sight-reading: its cover has every touch and the pages' element for VoiceOver.
    let sight: Bool
    @ObservedObject private var view = PdfViewModel.shared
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
                         white: spare(of: ObjectIdentifier(document)), controller: pdf, away: away,
                         touched: session.paperTouched, plays: sight ? nil : session.notes.map { notes in { notes.play() } })
                    .accessibilityHidden(true)
                    .task(id: layout.landscape ? nil : ObjectIdentifier(document), priority: .utility) {
                        guard !layout.landscape, white?.of != ObjectIdentifier(document), let pictures = PdfPictures(document) else { return }
                        let read = await pictures.whites()
                        if !Task.isCancelled { white = (ObjectIdentifier(document), read) }
                    }
                if contents.open { PolkaPdfAllPages(session: session, pdf: pdf) } else if !sight { spoken }
            } else if let problem = pdf.problem {
                PolkaMissingLine(words: problem, alignment: .center).padding(PolkaSpace.xl)
            }
        }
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

/// The notice of a PDF's own session, of a piece that is only a PDF.
private struct PolkaPdfTells: View {
    let session: PolkaPdfSession
    @ObservedObject private var told: PolkaTold

    init(session: PolkaPdfSession) {
        self.session = session
        told = session.told
    }

    var body: some View {
        if let notice = told.notice {
            PolkaPieceTold(notice: notice, text: session.text, bringBack: {}, read: { told.setRead($0, of: $1) })
        }
    }
}
