import Foundation

/// The note editor while it is open (testing item 15; `CheckModel.noteEditor`): the tool a press uses ("move", "add" or
/// "delete"), what Undo, Reset and Save can do, and the note the arrows and Delete act on.
struct NoteEditorState: Equatable, Sendable {
    var tool = "move"
    var canUndo = false
    var changed = false
    var canReset = false
    var picked: String?
}

/// A note moved (its new onset and length in ticks, and pitch), added, or taken out with the note editor open.
enum NoteEdit: Equatable, Sendable {
    case change(id: String, onset: Int, pitch: Int, length: Int)
    case add(onset: Int, pitch: Int, length: Int)
    case remove(id: String)
}
