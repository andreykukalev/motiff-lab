import Foundation

/// The pencil's tools (kit «Лист на пюпитре»; canvas B-17, B-93): the phrases' boundary and the musician's own finger
/// digits.
enum PolkaPencilTool: Equatable {
    case boundary, fingers
}

/// The pencil of the piece screen: which of its tools has the notes. One at a time: the boundary tool takes every
/// tap on the sheet, the fingers' tool a notehead's. It holds no state of its own: the boundary tool is
/// `PhraseSignsModel.tool` (turned by PolkaPiecePhrases) and the fingers' tool `FingeringModel.taking`.
@MainActor
struct PolkaPencil {
    private let piece: OpenPiece
    private let phrases: PolkaPiecePhrases
    private let score: ScoreController

    init(_ session: PolkaPieceSession) {
        piece = session.piece
        phrases = session.phrases
        score = session.score
    }

    /// The tool that is on, by the two models' state; nil while the pencil is put away.
    nonisolated static func tool(boundary: Bool, taking: FingeringModel.Taking?) -> PolkaPencilTool? {
        if boundary { return .boundary }
        return taking == .tool ? .fingers : nil
    }

    /// Whether the pencil's `tool` has the finger's touch of the empty paper (kit rules, «Скрыть панели», «Карандаш и правка
    /// нот»): while the finger writes, so not with the iPad's «Only draw with Apple Pencil», when the capsule goes too.
    nonisolated static func takesPaper(_ tool: PolkaPencilTool?, pencilOnly: Bool) -> Bool {
        tool != nil && !pencilOnly
    }

    /// The pencil put away by what takes the notes (the window «Падающие ноты», sight-reading, another view over them): neither tool is
    /// on, whichever was (review of #1081). Changes `PhraseSignsModel.tool` and what takes a notehead's tap.
    func putAway() {
        phrases.putPencilAway()
        if score.fingering.model.taking == .tool { score.fingering.take(tool: false) }
    }

    /// «Отменить» of the capsule: the last digit while the fingers' tool is on (B-93), else the last edit of the
    /// phrases.
    func undo(_ tool: PolkaPencilTool) {
        if tool == .fingers { score.fingering.undoDigit() } else { phrases.undoEdit() }
    }

    /// Whether the capsule's «Отменить» has a step to take back for `tool`.
    nonisolated static func canUndo(_ tool: PolkaPencilTool, digits: Int, phraseSteps: Bool) -> Bool {
        tool == .fingers ? digits > 0 : phraseSteps
    }

    /// The pencil taken with `tool`, or put away (nil). Changes `PhraseSignsModel.tool`, what takes a notehead's tap
    /// (`ScoreFingering.take`) and the pencil's first-open line; a note's digit chosen in «Пальцы» is not the
    /// pencil's, and the panel stays. On a piece opened only to read it is not taken, and the screen says why.
    func take(_ tool: PolkaPencilTool?) {
        guard tool == nil || piece.triesChange() else { return }
        phrases.setPencil(tool == .boundary)
        if tool == .fingers {
            phrases.closePencilHint()
            score.fingering.take(tool: true)
        } else if score.fingering.model.taking == .tool {
            score.fingering.take(tool: false)
        }
    }
}
