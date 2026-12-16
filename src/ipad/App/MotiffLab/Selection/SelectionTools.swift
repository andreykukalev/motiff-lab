import Foundation

/// The stylus menu's rules (#511 4.2), apart from the views so that they are tested.
enum StylusRules {
    /// The Pencil's «switch to previous» with selection by the place of the touch (v0.6.2, #601 H 5, the lead's decision 9):
    /// Select and the tool before it take turns, from any tool; back from Select with no tool before it, the Pen, as the
    /// turn of the Pen and Select was before. What the next turn goes back to comes with it.
    static func selectTurn(current: InteractionMode, before: InteractionMode?) -> (chosen: InteractionMode, before: InteractionMode?) {
        current == .select ? (before ?? .pen, nil) : (.select, current)
    }

    /// Whose history Undo and Redo act on (#521 9): each tool that edits has its own, and Navigate, which only moves the
    /// music, has none.
    enum UndoOwner: Equatable { case ink, selection, noteEdits, nothing }

    /// The history of the tool in force: the Pen's ink while the Pen is on; the roll's note edits while the roll is in Edit
    /// notes (the two never at once, RollInput.penOff); else the bar's mode: Select's selection, nothing in Navigate.
    static func undoOwner(penOn: Bool, mode: InteractionMode, rollEditing: Bool) -> UndoOwner {
        if penOn { return .ink }
        if rollEditing { return .noteEdits }
        switch mode {
        case .navigate: return .nothing
        case .select: return .selection
        case .edit: return .noteEdits
        case .pen: return .ink
        }
    }
}

/// Select's «По тактам / По долям» of before v0.6.4, kept on this device under `key`: no longer read (Andrei, 19:53Z, one
/// selection on the sixteenth grid), and taken off the device once, so an iPad that chose bars keeps nothing of it.
enum SelectBy {
    static let key = "selection.byBeats"

    static func forget(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
    }
}

extension ScoreController {
    /// The Pencil's double tap or squeeze on the score: «switch to previous» as StylusRules says; the rest as on a PDF.
    func scorePencilGesture(_ action: PencilGesture.Action, at point: CGPoint?) {
        guard action == .previous else {
            penModel.pencilGesture(action, at: point)
            return
        }
        let turn = StylusRules.selectTurn(current: penModel.penOn ? .pen : mode, before: toolBeforeSelect)
        toolBeforeSelect = turn.before
        chooseMode(turn.chosen)
    }

    /// A mode chosen in the ring, as in the bar: the Pen is the Pen being on; another mode leaves it.
    func chooseMode(_ chosen: InteractionMode) {
        if chosen == .pen {
            if !penModel.penOn { penModel.pen.writeOnChoosing() }
            penModel.penOn = true
        } else {
            mode = chosen
            penModel.penOn = false
        }
    }

    /// The history Undo and Redo act on now (#521 9): the tool's in force; none in Navigate, nor in Expand (#521 19.3).
    var undoOwner: StylusRules.UndoOwner {
        ExpandRules.undoOwner(focused: focusModel.focused, otherwise: StylusRules.undoOwner(penOn: penModel.penOn, mode: mode, rollEditing: rollEditing?() ?? false))
    }

    /// ⌘Z and the shelf's Undo (v1.11, the lead's decision 4): Undo of the tool in force; nothing in Navigate.
    func undoKey() {
        switch undoOwner {
        case .ink: penModel.undo()
        case .selection: undoSelection()
        case .noteEdits: if checkModel.noteEditor?.canUndo == true { checkModel.undoNoteEdit() }
        case .nothing: break
        }
    }

    /// ⇧⌘Z and the shelf's Redo: Redo of the tool in force; the note edits have none, nor has Navigate.
    func redoKey() {
        switch undoOwner {
        case .ink: penModel.redo()
        case .selection: redoSelection()
        case .noteEdits, .nothing: break
        }
    }

    /// Whether `undoKey` has something to take back: the shelf's Undo is grey in place without (as Select's row was).
    var canUndoKey: Bool {
        switch undoOwner {
        case .ink: penModel.canUndo
        case .selection: selectionModel.steps.canUndo
        case .noteEdits: checkModel.noteEditor?.canUndo == true
        case .nothing: false
        }
    }

    /// Whether `redoKey` has something to do again.
    var canRedoKey: Bool {
        switch undoOwner {
        case .ink: penModel.canRedo
        case .selection: selectionModel.steps.canRedo
        case .noteEdits, .nothing: false
        }
    }

    /// The piece's beat lines, as the screen reads them: the score is always sent them, as the one selection's edges stop
    /// on the sixteenth grid (v0.6.4, Andrei 19:53Z: no «По тактам / По долям»; the page draws the band and its beat ticks
    /// with the lines).
    func setBeatLines(_ lines: [Double]) {
        SelectBy.forget()
        pieceBeatLines = lines
        beatLines = lines
    }
}

extension RollController {
    /// A mode chosen on the roll's switch, one tool at a time (#521 10): Edit notes turns the bar's Pen off first.
    func chooseTool(_ mode: RollMode, score: ScoreController) {
        if RollInput.penOff(choosing: mode) { score.penModel.penOn = false }
        choose(mode, score: score)
    }
}
