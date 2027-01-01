import SwiftUI

/// The pencil on a PDF's pages (#1304, #1135; canvas B-71, B-73): its tools through the capsule, the stylus's steps told, and every
/// drawing of the pages in view rubbed out at once, as on the notes (PolkaPenErase).
extension PolkaPdfSession {
    /// The stylus tells and goes where this session says.
    func wireStylus() {
        PieceFileKeeper.shared.keep(piece, with: stylus)
        stylus.goes = { [weak self] in self?.go(to: $0) }
        stylus.panel.follow(panels) { [weak self] in self?.pencil != nil } turn: { [weak self] in self?.turnPencil($0) }
        stylus.tells.said = { [text] kind, move in PolkaStylusTells.say(kind, move, text) }
        stylus.tells.steppedOn = { [told] in told.close(offering: .putDrawingsBack) }
        stylus.writes.lost = { [text, told] in told.show(PolkaStylusTells.lost(text)) }
    }

    /// The panel's tool that is on; nil while the pencil is put away.
    var pencil: PolkaPencilTool? { stylus.writes.drawing.map(PolkaPencilTool.draw) }

    /// The pencil taken with `tool`, or put away (nil). All the pages at once close for it.
    func take(_ tool: PolkaPencilTool?) {
        let was = pencil != nil
        if case .draw(let hand)? = tool {
            contents.close()
            stylus.writes.draw(with: hand)
        } else {
            stylus.writes.stopDrawing()
        }
        if !was { stylus.side.settle() }
        stylus.panel.taken(pencil != nil, was: was)
    }

    /// The pencil turned on with the tool last in hand, or off.
    func turnPencil(_ on: Bool) {
        take(on ? .draw(stylus.writes.pen.active.hand) : nil)
    }

    /// The pages in view are to lose their drawings: `ask` opens the question, unless there are none.
    func askErase(_ ask: @escaping (ClosedRange<Int>) -> Void) {
        guard pdf.page > 0 else { return }
        let pages = pdf.inWhole
        Task {
            if await stylus.writes.strokes(on: pages).isEmpty { told.show(PolkaPenErase.told(false, pages, text)) } else { ask(pages) }
        }
    }

    func erase(_ pages: ClosedRange<Int>) {
        Task {
            if await stylus.writes.erase(pages) { told.show(PolkaPenErase.told(true, pages, text)) }
        }
    }
}

/// The pencil's tools over a PDF's map.
struct PolkaPdfCapsule: View {
    let session: PolkaPdfSession
    /// Observed for the tool in hand and the steps there are.
    @ObservedObject var pen: PdfPen
    let tool: PolkaPencilTool

    var body: some View {
        PolkaPencilCapsule(text: session.text, tools: PolkaPencilCapsule.onPages, chosen: tool, choose: { session.take($0) },
                           undo: .init(can: pen.canUndo) { session.stylus.back() }, redo: .init(can: pen.canRedo) { session.stylus.forward() }) { session.take(nil) }
    }
}

/// What stands over the shelf of a PDF: its map, and while the pencil draws its panel over that (PolkaFootPanel; canvas PS-11); and what is
/// told, on the line as over the notes (E-notice-2).
struct PolkaPdfFoot: View {
    let session: PolkaPdfSession
    /// Observed for the pencil's drawing tools.
    @ObservedObject var pen: PdfPen
    let away: Bool
    /// Asks whether every drawing on these pages goes.
    let ask: (ClosedRange<Int>) -> Void

    init(session: PolkaPdfSession, away: Bool, ask: @escaping (ClosedRange<Int>) -> Void) {
        self.session = session
        pen = session.stylus.writes
        self.away = away
        self.ask = ask
    }

    var body: some View {
        VStack(spacing: 0) {
            if let tool = session.pencil {
                line.padding(.bottom, PolkaSpace.sm)
                PolkaFootPanel(sign: true) {
                    PolkaPdfCapsule(session: session, pen: pen, tool: tool)
                    PolkaPenRow(text: session.text, pen: pen, pair: false) { session.askErase(ask) }
                }
            }
            PolkaPdfMap(session: session).overlay(alignment: .bottom) { if session.pencil == nil { line } }
        }
    }

    @ViewBuilder private var line: some View {
        if let notes = session.notes {
            PolkaPieceLine(session: notes, under: .pdf, openNotes: session.openNotes, pdfSteps: session.stylus)
        } else if !away {
            PolkaOnLine(clears: PolkaNotice.shownFor != nil) { PolkaPdfTells(session: session) }
        }
    }
}

/// The notice of a PDF's own session, of a piece that is only a PDF.
struct PolkaPdfTells: View {
    let session: PolkaPdfSession
    @ObservedObject private var told: PolkaTold

    init(session: PolkaPdfSession) {
        self.session = session
        told = session.told
    }

    var body: some View {
        if let notice = told.notice {
            PolkaPieceTold(notice: notice, text: session.text, bringBack: {}, offer: notice.offer.flatMap(action))
        }
    }

    private func action(_ offer: PolkaSessionNotice.Offer) -> PolkaAction? {
        let title = offer.title(session.text)
        switch offer {
        case .putDrawingsBack: return PolkaAction(title: title) { session.stylus.back() }
        case .putTakeBack:
            return PolkaAction(title: title) {
                told.close()
                session.takes?.putBack()
            }
        default: return nil
        }
    }
}
