import SwiftUI

/// The pencil on a PDF's pages (#1304, #1135; canvas B-71, B-73): its tools through the panel (PolkaPdfHand), and the stylus's steps told.
extension PolkaPdfSession {
    /// The stylus tells and goes where this session says.
    func wireStylus() {
        PieceFileKeeper.shared.keep(piece, with: stylus)
        stylus.goes = { [weak self] in self?.go(to: $0) }
        stylus.panel.follow(panels) { [weak self] in self?.pencil != nil } turn: { [weak self] in self?.turnPencil($0) } again: { [weak self] in
            let tool = self?.pencil
            return { self?.take(tool) }
        }
        stylus.tells.said = { [text] kind, move in PolkaStylusTells.say(kind, move, text) }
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
        if !was { stylus.signComes() }
        stylus.panel.taken(pencil != nil, was: was)
    }

    /// The pencil turned on with the tool last in hand, or off.
    func turnPencil(_ on: Bool) {
        take(on ? .draw(stylus.writes.pen.lasting) : nil)
    }
}

/// What stands over the shelf of a PDF: its map, and what is told, on the line as over the notes (E-notice-2), or over the pencil's panel.
struct PolkaPdfFoot: View {
    let session: PolkaPdfSession
    let away: Bool

    var body: some View {
        PolkaPdfMap(session: session).overlay(alignment: .bottom) { PolkaOverPencil(panel: session.stylus.panel) { _ in line } }
    }

    @ViewBuilder private var line: some View {
        if let notes = session.notes {
            PolkaPieceLine(session: notes, under: .pdf, openNotes: session.openNotes)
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
        case .putTakeBack:
            return PolkaAction(title: title) {
                told.close()
                session.takes?.putBack()
            }
        default: return nil
        }
    }
}
