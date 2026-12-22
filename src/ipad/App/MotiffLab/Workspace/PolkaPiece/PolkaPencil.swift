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
    private let phrases: PolkaPiecePhrases
    private let score: ScoreController

    init(_ session: PolkaPieceSession) {
        phrases = session.phrases
        score = session.score
    }

    /// The tool that is on, by the two models' state; nil while the pencil is put away.
    nonisolated static func tool(boundary: Bool, taking: FingeringModel.Taking?) -> PolkaPencilTool? {
        if boundary { return .boundary }
        return taking == .tool ? .fingers : nil
    }

    /// The pencil taken with `tool`, or put away (nil). Changes `PhraseSignsModel.tool`, what takes a notehead's tap
    /// (`ScoreFingering.take`) and the pencil's first-open line; a finger being pinned in a suggestion is not the
    /// pencil's and stays.
    func take(_ tool: PolkaPencilTool?) {
        phrases.setPencil(tool == .boundary)
        if tool == .fingers {
            phrases.closePencilHint()
            score.fingering.take(.tool)
        } else if score.fingering.model.taking == .tool {
            score.fingering.take(nil)
        }
    }
}
