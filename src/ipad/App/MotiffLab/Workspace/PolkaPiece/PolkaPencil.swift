import Foundation

/// The pencil's tools (kit «Лист на пюпитре»; canvas B-17, B-71…B-74, B-93): the phrases' boundary, the musician's own finger digits,
/// and what a finger draws with, which is the stylus's tool too.
enum PolkaPencilTool: Hashable {
    case boundary, fingers, draw(PenState.Hand)

    /// Those on the notes.
    static let onNotes: [Self] = [.boundary, .draw(.pencil), .draw(.marker), .draw(.fill), .fingers, .draw(.eraser)]
    /// Those on a PDF's pages, which have no bars.
    static let onPages: [Self] = [.draw(.pencil), .draw(.marker), .draw(.eraser)]
}

/// The pencil of the piece screen: which of its tools has the notes. One at a time: the boundary tool takes every
/// tap on the sheet, the fingers' tool a notehead's, a drawing tool the whole touch of one finger. It holds no state of its own: the
/// boundary tool is `PhraseSignsModel.tool` (turned by PolkaPiecePhrases), the fingers' tool `FingeringModel.taking`, a drawing
/// tool the pen's (`PenHolder.fingerOn` and its `inHand`). Whether its panel is open is `PencilPanel`'s.
@MainActor
struct PolkaPencil {
    let session: PolkaPieceSession
    let score: ScoreController
    private let phrases: PolkaPiecePhrases

    init(_ session: PolkaPieceSession) {
        self.session = session
        phrases = session.phrases
        score = session.score
    }

    /// The tool that is on; nil while the pencil is put away.
    var tool: PolkaPencilTool? {
        Self.tool(boundary: score.phraseSigns.tool, taking: score.fingering.model.taking, drawing: score.penModel.drawing)
    }

    /// The tool that is on, by the three models' state; nil while the pencil is put away.
    nonisolated static func tool(boundary: Bool, taking: FingeringModel.Taking?, drawing: PenState.Hand?) -> PolkaPencilTool? {
        if boundary { return .boundary }
        if taking == .tool { return .fingers }
        return drawing.map(PolkaPencilTool.draw)
    }

    /// The tool the pencil opens with: the one last in hand, the eraser too, or, on notes that take no marks (in another key), the phrases'.
    var first: PolkaPencilTool {
        score.penRefusal == nil ? .draw(score.penModel.pen.active.hand) : .boundary
    }

    /// The pencil put away by what takes the notes (the panel «Падающие ноты», sight-reading, another view over them): no tool is
    /// on, whichever was (review of #1081). Changes `PhraseSignsModel.tool`, what takes a notehead's tap and whether a finger writes.
    func putAway() {
        phrases.putPencilAway()
        if score.fingering.model.taking == .tool { score.fingering.take(tool: false) }
        score.penModel.stopDrawing()
        score.stylus.panel.taken(false, was: false)
    }

    /// «Заметка» of the panel (ST-13): a note in words over the place the musician chose, or the bar with the cursor where none is. The
    /// note's panel puts the pencil away (PolkaNoteOpens).
    func note() {
        guard let ticks = noteTicks else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        score.startNote(over: ticks)
    }

    /// «Раздел» of the panel: the sections are marked over the whole piece, where the pencil is put away.
    func section() {
        guard session.piece.triesChange(), let beside = session.tools.acts.beside else { return }
        session.tools.panels.bringBack()
        beside.showWhole(in: session)
        session.offers.structure.marking.begin()
    }

    private var noteTicks: Range<Double>? {
        if let chosen = score.selectionModel.chosen { return chosen.onset..<chosen.end }
        return session.player.barNumber(at: session.player.tick).flatMap { session.player.barBeats.span(bars: $0...$0) }
    }

    /// «Отменить» of the panel: the last digit while the fingers' tool is on (B-93), the last stroke, rubbing or fill while a
    /// drawing one is, else the last edit of the phrases.
    func undo(_ tool: PolkaPencilTool) {
        switch tool {
        case .fingers: score.fingering.undoDigit()
        case .boundary: phrases.stepEdit(redo: false)
        case .draw: score.stylus.back()
        }
    }

    /// «Вернуть» of the panel: what «Отменить» took back last; a digit is only set again.
    func redo(_ tool: PolkaPencilTool) {
        switch tool {
        case .fingers: break
        case .boundary: phrases.stepEdit(redo: true)
        case .draw: score.stylus.forward()
        }
    }

    /// Whether the panel's «Отменить» has a step to take back for `tool`.
    nonisolated static func canUndo(_ tool: PolkaPencilTool, digits: Int, phraseSteps: Bool, strokes: Bool) -> Bool {
        switch tool {
        case .fingers: digits > 0
        case .boundary: phraseSteps
        case .draw: strokes
        }
    }

    /// Whether its «Вернуть» has a step to do again.
    nonisolated static func canRedo(_ tool: PolkaPencilTool, phraseSteps: Bool, strokes: Bool) -> Bool {
        switch tool {
        case .fingers: false
        case .boundary: phraseSteps
        case .draw: strokes
        }
    }

    /// The pencil taken with `tool`, or put away (nil). Changes `PhraseSignsModel.tool`, what takes a notehead's tap
    /// (`ScoreFingering.take`), whether a finger writes and the pencil's first-open line; a note's digit chosen in «Пальцы» is not the
    /// pencil's, and the panel stays. Taken, it closes «Падающие ноты» (`PolkaFallingWindow.leave`), whose place its own panel takes. On a piece opened
    /// only to read it is not taken, and the screen says why.
    func take(_ tool: PolkaPencilTool?) {
        guard tool == nil || session.piece.triesChange() else { return }
        let was = self.tool != nil
        if tool != nil { session.tools.window.leave() }
        phrases.setPencil(tool == .boundary)
        if tool == .fingers {
            score.fingering.take(tool: true)
        } else if score.fingering.model.taking == .tool {
            score.fingering.take(tool: false)
        }
        if case .draw(let hand) = tool {
            score.penModel.draw(with: hand)
        } else {
            score.penModel.stopDrawing()
        }
        if !was { score.stylus.side.settle() }
        score.stylus.panel.taken(tool != nil, was: was)
        if tool != nil { phrases.closePencilHint() }
    }
}
