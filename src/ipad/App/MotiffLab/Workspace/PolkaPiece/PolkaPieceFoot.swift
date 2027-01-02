import SwiftUI

/// The screen's foot over the shelf: the piece's map (PolkaPieceMap), always there, and over it, while a tool of the pencil is in hand, the pencil's
/// panel (PolkaFootPanel; canvas PS-05): its tools (PolkaPencilCapsule) and under them the fingers' row (B-93) or the colours' (PolkaPenRow). What is
/// told stands on the map's line, or over the panel (PolkaPieceLine).
struct PolkaPieceFoot: View {
    let session: PolkaPieceSession
    @ObservedObject var fingering: FingeringModel
    /// Observed for the pencil's drawing tools and their steps.
    @ObservedObject var pen: PenModel
    /// Observed for the boundary tool (`PhraseSignsModel.tool`) and its steps.
    @ObservedObject var signs: PhraseSignsModel
    @ObservedObject var selection: SelectionModel
    /// The library's labels, for a label's walk (PolkaPieceLine).
    let links: PolkaLabelLinks?
    /// The place's popover is open over the middle of the shelf.
    let popover: Bool
    /// «Метка приёма» is open (PolkaPieceLine).
    let labelling: Bool
    /// The pencil taken with a tool, or put away (nil).
    let pencil: (PolkaPencilTool?) -> Void
    /// Opens a dialog over the screen.
    let ask: (PolkaPieceDialog) -> Void

    init(session: PolkaPieceSession, links: PolkaLabelLinks?, popover: Bool, labelling: Bool, pencil: @escaping (PolkaPencilTool?) -> Void = { _ in },
         ask: @escaping (PolkaPieceDialog) -> Void = { _ in }) {
        self.session = session
        fingering = session.score.fingering.model
        pen = session.score.penModel
        signs = session.score.phraseSigns
        selection = session.score.selectionModel
        self.links = links
        self.popover = popover
        self.labelling = labelling
        self.pencil = pencil
        self.ask = ask
    }

    var body: some View {
        let tool = PolkaPencil.tool(boundary: signs.tool, taking: fingering.taking, drawing: pen.drawing)
        VStack(spacing: 0) {
            if let tool {
                PolkaPieceLine(session: session, under: .row, besidePopover: popover, labelling: labelling).padding(.bottom, PolkaSpace.sm)
                PolkaFootPanel(sign: true) {
                    capsule(tool)
                    if fingering.taking == .tool {
                        PolkaFingersRow(score: session.score, text: session.text)
                    } else if pen.fingerOn {
                        PolkaPenRow(text: session.text, pen: pen, pair: true) { PolkaPencil(session).askErase(ask) }
                    }
                }
            }
            PolkaPieceMap(session: session)
                .overlay(alignment: .bottom) {
                    if tool == nil {
                        PolkaPieceLine(session: session, under: .notes, links: links, besidePopover: popover, labelling: labelling)
                    }
                }
        }
    }

    /// The pencil's tools with `tool` on.
    private func capsule(_ tool: PolkaPencilTool) -> some View {
        let taken = PolkaPencil(session)
        let canUndo = PolkaPencil.canUndo(tool, digits: fingering.digits.count, phraseSteps: selection.phraseSteps.canUndo, strokes: pen.canUndo)
        let canRedo = PolkaPencil.canRedo(tool, phraseSteps: selection.phraseSteps.canRedo, strokes: pen.canRedo)
        return PolkaPencilCapsule(text: session.text, tools: PolkaPencilCapsule.onNotes(writing: pen.pen.writing.hand), chosen: tool,
                                  refused: session.score.penRefusal.map { session.text[$0] }, choose: pencil, note: taken.note,
                                  undo: .init(can: canUndo) { taken.undo(tool) }, redo: .init(can: canRedo) { taken.redo(tool) }) { pencil(nil) }
    }
}
