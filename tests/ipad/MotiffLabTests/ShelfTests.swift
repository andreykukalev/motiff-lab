import Combine
import XCTest

@testable import MotiffLab

/// The bottom shelf of «Пюпитр» (v1.11 bottom-shelf, plan items 2 and 3): its Undo and Redo of the tool in force and the
/// layouts it tries as its room runs out.
@MainActor
final class ShelfTests: XCTestCase {
    /// The shelf's Undo goes live as soon as the roll's note editor opens: the roll tells what observes it when its mode
    /// as shown changes, the editor opened or closed (`RollController.shownMode`, read by `ScoreController.rollEditing`).
    func testTheRollTellsItsObserversWhenTheEditorOpens() {
        let roll = RollController()
        roll.mode = .edit
        XCTAssertEqual(roll.shownMode, .navigate, "Edit notes chosen, the editor not open yet")
        var told = 0
        let watching = roll.objectWillChange.sink { told += 1 }
        defer { watching.cancel() }
        roll.showEditor(NoteEditorState())
        XCTAssertEqual(roll.shownMode, .edit)
        XCTAssertGreaterThan(told, 0, "the editor opened is published")
    }
}
