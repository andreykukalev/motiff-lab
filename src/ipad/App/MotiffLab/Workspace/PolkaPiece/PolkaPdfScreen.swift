import SwiftUI

/// The piece screen of the kit «Полка» for a piece that is only a PDF (kit rules, «Полка „Место в центре“, PDF и скрытие
/// панелей»; canvas PS-09, PS-14, PS-16): the pages on white paper between the top bar and the strip of pages, over the
/// shelf without what needs a sound (PolkaPdfShelf). Laid out by the piece screen's one frame (PolkaPieceFrame); a touch
/// of a page puts the panels away and the pages take the whole screen. Its state is its session's (PolkaPdfSession).
struct PolkaPdfScreen: View {
    @StateObject private var session: PolkaPdfSession
    let details: PolkaPieceDetails?
    let saved: @MainActor (URL) -> Void
    let back: () -> Void
    @Environment(\.scenePhase) private var scenePhase

    init(piece: OpenPiece, details: PolkaPieceDetails? = nil, saved: @escaping @MainActor (URL) -> Void, back: @escaping () -> Void) {
        _session = StateObject(wrappedValue: PolkaPdfSession(piece: piece))
        self.details = details
        self.saved = saved
        self.back = back
    }

    var body: some View {
        PolkaPanelsReader(panels: session.panels) { away in
            PolkaPieceFrame(bare: session.sightReading, hasStrip: true, away: away, fills: true, bringBack: session.panels.bringBack) { _ in
                PolkaPdfHeader(session: session, pdf: session.pdf, details: details, back: back)
            } content: { layout, _ in
                PolkaPdfSheet(session: session, pdf: session.pdf, landscape: layout.landscape, away: away)
                    .padding(.top, session.sightReading ? PolkaMeasure.sightBand : 0)
                    .overlay {
                        if session.sightReading {
                            PolkaPdfSightReading(session: session, pdf: session.pdf)
                        } else if !away {
                            PolkaPdfTold(told: session.told, text: session.text)
                        }
                    }
            } panel: { _ in
                EmptyView()
            } strip: {
                PolkaPdfStrip(pdf: session.pdf)
            } shelf: { _ in
                PolkaPdfShelf(session: session, pdf: session.pdf)
            } over: {
                if away { PolkaPaperHint(text: session.text) }
            }
            .onChange(of: away) { _, away in
                UIAccessibility.post(notification: .announcement, argument: session.text[PolkaPanelsFollow.said(away: away)])
            }
        }
        .task { await session.appeared() }
        .onDisappear { session.disappeared(saved: saved) }
        .onChange(of: scenePhase) { _, phase in if phase != .active { session.pdf.keepView() } }
        .onChange(of: details?.told) { _, told in if let told { session.told.show(told) } }
    }
}

/// The top bar of a PDF's screen (canvas PS-09): the way back, the title as the library has it, and «Ещё» with
/// «Игра с листа», «Сведения о пьесе» and «Спрятать панели», the way to put them away without touching a page. The pencil comes with
/// phrases and marks on a PDF.
private struct PolkaPdfHeader: View {
    let session: PolkaPdfSession
    @ObservedObject var pdf: PdfController
    let details: PolkaPieceDetails?
    let back: () -> Void

    var body: some View {
        let text = session.text
        PolkaPieceTopBar(title: details?.title ?? session.piece.title, back: PolkaAction(title: text["polkaPiece.library"], perform: back)) {
            PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                VStack(spacing: 0) {
                    if session.mayHidePanels {
                        PolkaMoreItem(title: text["polkaPiece.sightReading"], sign: .canvas(.sightReading), close: close, action: session.startSightReading)
                    }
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
    let landscape: Bool
    let away: Bool

    var body: some View {
        ZStack {
            PolkaColor.paper
            if let document = pdf.document {
                PdfPages(document: document, shown: PolkaPdfSession.shown(landscape: landscape), landscape: landscape, controller: pdf,
                         away: away || session.sightReading, touched: session.paperTouched)
                    .accessibilityHidden(true)
                if !session.sightReading { spoken }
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

/// Sight-reading over a PDF: its slider and the pages in view over the pages, never on their print.
private struct PolkaPdfSightReading: View {
    let session: PolkaPdfSession
    @ObservedObject var pdf: PdfController

    var body: some View {
        let shown = PolkaPdfSession.numbers(first: pdf.page, last: pdf.lastPage) + " " + session.text.format("polkaPdf.of", String(pdf.pageCount))
        PolkaSightReading(text: session.text, spoken: PolkaPdfShelf.spoken(pdf, session.text), shown: shown, banded: true,
                          turn: { pdf.turn($0) }, leave: session.endSightReading)
    }
}

/// The notice over the pages' foot, as the notes' stands over theirs.
private struct PolkaPdfTold: View {
    @ObservedObject var told: PolkaTold
    let text: UIText

    var body: some View {
        PolkaPieceOverFoot {
            if let notice = told.notice {
                PolkaPieceTold(notice: notice, text: text, bringBack: {}, read: { told.setRead($0, of: $1) })
            }
        }
    }
}
