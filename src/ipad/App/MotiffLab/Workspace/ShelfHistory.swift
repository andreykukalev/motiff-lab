import SwiftUI

/// Undo and Redo at the left end of the bottom shelf (v1.11 plan item 2, the lead's decision 4), in place of Select's
/// capsule over the page: the history of the tool in force, as ⌘Z and ⇧⌘Z (`ScoreController.undoKey`, `undoOwner`): the
/// selection's in Select, the Pen's ink while it writes, the roll's note edits in Edit notes; grey in place where there is
/// nothing to take back or do again, and in Navigate and focus, which have no history, so the shelf never shifts as the
/// mode changes (E-shelf-1).
struct ShelfHistory: View {
    @ObservedObject var score: ScoreController
    @ObservedObject var penModel: PenModel
    @ObservedObject var selectionModel: SelectionModel
    @ObservedObject var checkModel: CheckModel
    /// Observed for its `focused`, which takes the history away (`ExpandRules.undoOwner`).
    @ObservedObject var focusModel: FocusModel
    /// Observed for its mode: in Edit notes the history is the note edits' (`ScoreController.rollEditing`), live as soon as
    /// the editor opens.
    @ObservedObject var roll: RollController
    let text: UIText

    var body: some View {
        HStack(spacing: 0) {
            Button { score.undoKey() } label: { Icon(name: "undo") }
                .buttonStyle(DSIconItemStyle())
                .disabled(!score.canUndoKey)
                .accessibilityLabel(text["selection.undo"])
                .help(text["selection.undo"])
            Button { score.redoKey() } label: { Icon(name: "undo").scaleEffect(x: -1, y: 1) }
                .buttonStyle(DSIconItemStyle())
                .disabled(!score.canRedoKey)
                .accessibilityLabel(text["selection.redo"])
                .help(text["selection.redo"])
        }
    }
}
