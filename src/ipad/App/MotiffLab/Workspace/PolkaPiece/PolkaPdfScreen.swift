import SwiftUI

/// The piece screen of the kit «Полка» for a piece that is only a PDF (kit rules, «Полка „Место в центре“, PDF и скрытие
/// панелей»; canvas PS-09, PS-14, PS-16, PS-17): the pages, white in both themes, between the top bar and the strip of pages, over the
/// shelf without what needs a sound (PolkaPdfShelf). Laid out by the piece screen's one frame (PolkaPieceFrame); a touch
/// of a page puts the panels away and the pages take the whole screen. Its state is its session's (PolkaPdfSession).
struct PolkaPdfScreen: View {
    @StateObject private var session: PolkaPdfSession
    let details: PolkaPieceDetails?
    let saved: @MainActor (URL) -> Void
    let back: () -> Void

    init(piece: OpenPiece, details: PolkaPieceDetails? = nil, saved: @escaping @MainActor (URL) -> Void, back: @escaping () -> Void) {
        _session = StateObject(wrappedValue: PolkaPdfSession(piece: piece))
        self.details = details
        self.saved = saved
        self.back = back
    }

    var body: some View {
        PolkaPdfFrame(session: session) {
            PolkaPdfHeader(session: session, pdf: session.pdf, details: details, back: back)
        } panel: { _ in
            EmptyView()
        } shelf: { _ in
            PolkaPdfShelf(session: session, pdf: session.pdf)
        }
        .onDisappear { session.disappeared(saved: saved) }
        .onChange(of: details?.told) { _, told in if let told { session.told.show(told) } }
    }
}

/// A PDF's pages in the piece screens' one frame, of a piece that is only a PDF and over the notes of one that has both
/// (PolkaPiecePdfScreen): the pages take the whole screen while the panels are away, their strip stands over the shelf.
struct PolkaPdfFrame<Header: View, Panel: View, Shelf: View>: View {
    let session: PolkaPdfSession
    var panelOpen = false
    var panelHeight = PolkaPanelHeight.normal
    @ViewBuilder let header: () -> Header
    @ViewBuilder let panel: (PolkaPiecePanelLayout) -> Panel
    @ViewBuilder let shelf: (_ landscape: Bool) -> Shelf
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        PolkaPanelsReader(panels: session.panels) { away in
            PolkaPieceFrame(panelOpen: panelOpen, panelHeight: panelHeight, hasStrip: true, away: away, fills: true, bringBack: session.panels.bringBack) { _ in
                header()
            } content: { layout, open in
                PolkaPdfSheet(session: session, pdf: session.pdf, contents: session.contents, landscape: layout.landscape, away: away, panel: open && !away ? layout : nil)
                    .overlay { if !away { PolkaPdfTold(session: session).polkaOnPage() } }
            } panel: { layout in
                panel(layout)
            } strip: {
                PolkaPdfStrip(session: session, pdf: session.pdf).overlay(alignment: .bottom) {
                    // What the notes tell stands on the line as over them (E-notice-2).
                    if let notes = session.notes {
                        PolkaPieceTellsOnLine(session: notes, besidePopover: false, openNotes: session.openNotes)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            } shelf: { wide in
                shelf(wide)
            } over: {
                if away {
                    PolkaAwayFoot(text: session.text, takes: session.notes?.tools.takes) {
                        if let notes = session.notes { PolkaPieceTells(session: notes, openNotes: session.openNotes) } else { PolkaPdfTells(session: session) }
                    }
                    .polkaOnPage()
                    if let counting = session.notes?.tools.counting { PolkaPdfCount(counting: counting).polkaOnPage() }
                }
            }
            // Over the notes their own screen says it (PolkaPanelsFollow).
            .onChange(of: away) { _, away in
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

/// The top bar of a PDF's screen (canvas PS-09, PS-12): the way back, the title as the library has it, «PDF | Ноты» where
/// the piece has notes too (`materials`), and «Ещё» with «Сведения о пьесе» and «Спрятать панели», the way to put them away
/// without touching a page. The pencil comes with phrases and marks on a PDF.
struct PolkaPdfHeader: View {
    let session: PolkaPdfSession
    @ObservedObject var pdf: PdfController
    let details: PolkaPieceDetails?
    var materials: PolkaPieceMaterials?
    /// The count before the notes' sound, seen here too.
    var counting: PolkaCounting?
    let back: () -> Void

    var body: some View {
        let text = session.text
        PolkaPieceTopBar(title: details?.title ?? session.piece.title, counting: counting,
                         back: PolkaAction(title: text["polkaPiece.library"], perform: back)) {
            if let materials { PolkaSourceSwitch(materials: materials) }
            PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                VStack(spacing: 0) {
                    if let open = details?.open {
                        PolkaMoreItem(title: text["polkaLibrary.details"], sign: .icon(.info), close: close, action: open)
                    }
                    if session.mayHidePanels {
                        PolkaMoreItem(title: text["polkaPiece.panels.hide"], sign: .canvas(.hidePanels), close: close, action: session.panels.hide)
                    }
                }
                .frame(width: PolkaSize.panelWidth)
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
    let landscape: Bool
    let away: Bool
    /// The panel open beside the pages, or under them upright.
    let panel: PolkaPiecePanelLayout?

    var body: some View {
        ZStack {
            PolkaColor.paper
            if let document = pdf.document {
                PdfPages(document: document, shown: PolkaPdfSession.shown(landscape: landscape, beside: panel != nil), landscape: landscape,
                         controller: pdf, away: away, below: landscape ? 0 : panel?.height ?? 0, touched: session.paperTouched, plays: session.notes.map { notes in { notes.play() } })
                    .accessibilityHidden(true)
                if contents.open { PolkaPdfAllPages(session: session, pdf: pdf) } else { spoken }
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

/// The notices over the pages' foot: with notes under them, that their sound still loads; else what the PDF's own session
/// tells.
private struct PolkaPdfTold: View {
    let session: PolkaPdfSession

    var body: some View {
        PolkaPieceOverFoot {
            if let notes = session.notes {
                PolkaSoundLoadingNotice(session: notes)
            } else {
                PolkaPdfTells(session: session)
            }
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
