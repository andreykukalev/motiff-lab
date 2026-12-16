import Foundation

// The piano roll as a place to edit notes (#479 item 23): where it is on screen, the selection made on it and its mode.
// The roll is the web app's (RollController).

/// Where the roll is on screen (#495 BUG-01): in its drawer, or over the card in focus (Expand). The roll has one web view,
/// so one holder has it: of the place shown, the newest, never one that is going or of another place.
enum RollPlace: Equatable, Sendable {
    case drawer, focus

    /// The place shown: the drawer while it is open, else the card in focus showing the phrase as a roll; nil for neither.
    static func shown(drawerOpen: Bool, focused: Bool, focusRoll: Bool) -> RollPlace? {
        if drawerOpen { return .drawer }
        return focused && focusRoll ? .focus : nil
    }

    /// Of the holders there are (each one's place and the order it was made in), the one that has the web view: the newest
    /// of the place shown; nil while no place is shown, or none of its holders is made yet.
    static func holder(for place: RollPlace?, among holders: [(place: RollPlace, made: Int)]) -> Int? {
        guard let place else { return nil }
        return holders.filter { $0.place == place }.map { $0.made }.max()
    }
}

/// What the player chose on the roll's bar numbers or the selection's handles: a bar tapped, which selects that bar; or a
/// stretch dragged across, which selects by beats where the score does (#349, the modes) and by bars otherwise. It is the
/// one selection of the score, the pill and the loop strip, so whatever is chosen here shows on the score at once.
enum RollPick: Equatable, Sendable {
    case bars(first: Int, last: Int, extend: Bool)
    case beats(Range<Double>)

    /// From the roll's `range` message (RollRange): the ticks from where the drag began to where it ended, either way round.
    init(_ range: RollRange, byBeats: Bool) {
        if byBeats, !range.click, let from = range.from, let to = range.to {
            let start = min(from, to)
            self = .beats(start..<max(max(from, to), start + 1))
        } else {
            self = .bars(first: Int(range.first), last: Int(range.last), extend: range.extend)
        }
    }
}

extension RollController {
    /// Chooses a mode on the roll's switch: Edit notes opens the note editor; Navigate closes it unless it holds changes,
    /// which wait for Cancel or Save (RollMode.choose).
    func choose(_ mode: RollMode, score: ScoreController) {
        let editor = score.checkModel.noteEditor
        let action = RollMode.choose(mode, editorOpen: editor != nil, changed: editor?.changed ?? false)
        if action.openEditor { score.checkModel.beginNoteEdit() }
        if action.closeEditor { score.checkModel.cancelNoteEdit() }
        self.mode = mode
    }
}
