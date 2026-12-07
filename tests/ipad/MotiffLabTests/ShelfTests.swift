import Combine
import XCTest

@testable import MotiffLab

/// The bottom shelf of «Пюпитр» (v1.11 bottom-shelf, plan items 2 and 3): its Undo and Redo of the tool in force and the
/// layouts it tries as its room runs out.
@MainActor
final class ShelfTests: XCTestCase {
    /// E-shelf-2, E-shelf-6: roomiest first; with a selection the full room with every action is tried first, so a wide
    /// landscape shelf keeps the tempo, the metronome and the roll; then the actions go one by one, and last the place and
    /// Цикл go short.
    func testTheShelfTriesTheFullRoomFirstAndTheShortPlaceLast() {
        XCTAssertEqual(Pill.fits(actions: nil), [
            Pill.Fit(room: .full), Pill.Fit(room: .compact), Pill.Fit(room: .tight), Pill.Fit(room: .tight, short: true),
        ])
        XCTAssertEqual(Pill.fits(actions: 2), [
            Pill.Fit(room: .full, actions: 2), Pill.Fit(room: .compact, actions: 2), Pill.Fit(room: .tight, actions: 2),
            Pill.Fit(room: .tight, actions: 1), Pill.Fit(room: .tight, actions: 0), Pill.Fit(room: .tight, actions: 0, short: true),
        ])
        XCTAssertEqual(Pill.fits(actions: 0).first, Pill.Fit(room: .full, actions: 0), "«Ещё…» alone, beside the tempo")
        XCTAssertEqual(Set(Pill.fits(actions: 4)).count, Pill.fits(actions: 4).count, "each layout once")
    }

    /// E-key-18: with the key (v1.13), the full room is tried with its words, its name alone and with it in «⋯», before the
    /// tempo, the metronome and the roll give way; out of the full room it is in «⋯» with the tempo.
    func testTheKeyGivesWayBeforeTheTempo() {
        XCTAssertEqual(Pill.fits(actions: nil, key: true), [
            Pill.Fit(room: .full, key: .words), Pill.Fit(room: .full, key: .name), Pill.Fit(room: .full, key: .more),
            Pill.Fit(room: .compact), Pill.Fit(room: .tight), Pill.Fit(room: .tight, short: true),
        ])
        let selected = Pill.fits(actions: 2, key: true)
        XCTAssertEqual(Array(selected.prefix(4)), [
            Pill.Fit(room: .full, actions: 2, key: .words), Pill.Fit(room: .full, actions: 2, key: .name),
            Pill.Fit(room: .full, actions: 2, key: .more), Pill.Fit(room: .compact, actions: 2),
        ])
        XCTAssertEqual(Array(selected.dropFirst(3)), Array(Pill.fits(actions: 2).dropFirst()), "then as without the key")
    }

    /// E-shelf-6: the place short is its bar alone, the pickup by its name, held at this piece's widest.
    func testThePlaceShortIsItsBarAlone() {
        let ru = UIText(language: "ru")
        let en = UIText(language: "en")
        XCTAssertEqual(BarBeat(bar: 7, beat: 2).barWords(ru), "такт 7")
        XCTAssertEqual(BarBeat(bar: 7, beat: 2).barWords(en), "bar 7")
        XCTAssertEqual(BarBeat(bar: 0, beat: 3).barWords(ru), "затакт")
        let beats = BarBeats.read([.init(at: 0, downbeat: true, bar: 1, beat: 1), .init(at: 1920, downbeat: true, bar: 112, beat: 4)])
        XCTAssertEqual(beats.widest(ru, short: true), ["такт 888", "затакт"])
        XCTAssertEqual(beats.widest(en), ["bar 888, beat 8", "pickup, beat 8"])
    }

    /// E-shelf-1: the shelf's Undo and Redo, ⌘Z's and the stylus menu's, act on the tool in force: the selection's steps in
    /// Select, nothing in Navigate or in focus, the Pen's ink while it is on, the note edits while the roll edits notes.
    func testUndoAndRedoAreTheToolInForcesHistory() {
        let piece = OpenPiece(id: 9_000_931, title: "Shelf", pages: [], timemap: "")
        var history = SelectionHistory<SelectionSpan>()
        history.record(from: nil, to: SelectionSpan(onset: 0, end: 1920), gesture: "g1")
        SelectionHistories.keep(history, of: SelectionHistories.key(piece))
        let score = ScoreController()
        score.selectionModel.open(piece)
        defer { SelectionHistories.keep(SelectionHistory(), of: "") }

        score.mode = .navigate
        XCTAssertFalse(score.canUndoKey, "Navigate has no history")
        score.mode = .select
        XCTAssertTrue(score.canUndoKey, "Select's step")
        XCTAssertFalse(score.canRedoKey, "nothing undone yet")
        XCTAssertEqual(score.ringModes.canUndo, score.canUndoKey, "the stylus menu's Undo is the same")

        score.penModel.penOn = true
        XCTAssertEqual(score.undoOwner, .ink)
        XCTAssertFalse(score.canUndoKey, "the Pen's ink, which has no step, not the selection's")
        XCTAssertFalse(score.ringModes.canUndo)
        score.penModel.penOn = false

        var editing = true
        score.rollEditing = { editing }
        XCTAssertEqual(score.undoOwner, .noteEdits)
        XCTAssertFalse(score.canUndoKey, "no note edit yet")
        XCTAssertFalse(score.canRedoKey, "the note edits have no Redo")
        editing = false
        XCTAssertTrue(score.canUndoKey)
    }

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
