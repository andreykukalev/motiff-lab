import Foundation

/// The stylus' fill of bars on the score (finding 31, #1303): what the page shaded (`coloured`, PenModel.fill) becomes
/// music-core's highlights (HighlightPaint), each change sent
/// as `highlight.remove` and `highlight.add` and drawn once, at its last call, and handed back to the pen, which keeps it
/// in its history and sends it again, or reversed, for its Redo and Undo (`recolour`, v1.4 i-5), drawn by the step's ink
/// call after it when there is one. The selection never changes. In the pen's ink queue (PenModel), so each change meets the highlights as the one before left them.
extension ScoreController {
    func fillBars(_ span: Range<Double>, _ fill: BarFill) async -> Recolouring {
        stylus.showDrawings()
        let there = marksModel.marks.highlights
        let change = switch fill {
        case .lay(let ink): HighlightPaint.colouring(span, ink.rawValue, over: there)
        case .clear: HighlightPaint.uncolouring([span], over: there)
        }
        let made = await paint(change)
        // The page shows what the stylus went over until the marks are drawn again.
        if made.isEmpty, let piece { await changeMarks(piece.id, .inkRemove, ["ids": [String]()], draws: true) }
        return made
    }

    /// A step is made only of the highlights as it left them, since the piece's file may be older than the pen's journal.
    func recolour(_ change: Recolouring, draws: Bool) async {
        let there = marksModel.marks.highlights
        guard HighlightPaint.ids(of: change.taken, over: there).count == change.taken.count, HighlightPaint.ids(of: change.laid, over: there).isEmpty else { return }
        _ = await paint(change, draws: draws)
    }

    /// Sends the change, its answer drawn at its last call unless `draws` is false, and answers what was sent: nothing
    /// without a piece open, or where music-core took none of it.
    private func paint(_ change: Recolouring, draws: Bool = true) async -> Recolouring {
        guard let piece, !change.isEmpty else { return Recolouring() }
        let removed = HighlightPaint.ids(of: change.taken, over: marksModel.marks.highlights)
        var taken = false
        for (index, id) in removed.enumerated() {
            taken = await changeMarks(piece.id, .highlightRemove, ["id": id], draws: draws && change.laid.isEmpty && index == removed.count - 1) || taken
        }
        for (index, laid) in change.laid.enumerated() {
            var request: [String: Any] = ["span": ["onset": Int(laid.onset), "end": Int(laid.end)], "colour": laid.colour]
            if !laid.notes.isEmpty { request["notes"] = laid.notes }
            taken = await changeMarks(piece.id, .highlightAdd, request, draws: draws && index == change.laid.count - 1) || taken
        }
        return taken ? change : Recolouring()
    }
}
