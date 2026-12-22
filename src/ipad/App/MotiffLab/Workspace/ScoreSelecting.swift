import Foundation

/// ScoreController's part of the selection (#338, #349, #511 section 11; SelectionModel owns it): selecting through
/// music-core by a span, by beats or by bars, clearing, the band drawn over it with the phrase it is, the beat lines it
/// snaps to sent to the page, a passage selected and brought into view, and its Undo and Redo, what follows them (the play
/// range, Expand's card) included.
extension ScoreController {
    /// Selects a passage through music-core, which keeps it within what a selection may hold; with `gesture`, as part of
    /// that gesture's step of the history; `replaces` for a new selection in place of the one there was (a phrase's
    /// number or a section's letter tapped, PhraseSignsModel.swift).
    func select(_ start: Double, _ end: Double, gesture: String? = nil, step: Bool = true, replaces: Bool = false) async {
        await select(request: "{\"span\": {\"onset\": \(Int(start)), \"end\": \(Int(end))}}", gesture: gesture, step: step, replaces: replaces)
    }

    /// Selects a passage by beats (#349): music-core takes its edges out to the beat lines. A drag on the score or on the
    /// roll's bar numbers and handles (#479 item 23), where the score selects by beats.
    func selectBeats(_ start: Double, _ end: Double, gesture: String? = nil) {
        Task { await select(request: Self.beatsRequest(start, end), gesture: gesture) }
    }

    /// A passage by beats, as music-core's `select` takes it: its edges out to the beat lines.
    static func beatsRequest(_ start: Double, _ end: Double) -> String {
        "{\"span\": {\"onset\": \(Int(start)), \"end\": \(Int(end))}, \"snap\": \"beat\"}"
    }

    /// Selects whole bars, as the piano roll picks them; a tap that extends takes the selection to the bar tapped.
    func selectBars(_ first: Int, _ last: Int, extend: Bool, gesture: String? = nil) {
        var from = first
        var to = last
        if extend, let selection = selectionModel.selection {
            if first < selection.firstBar { to = selection.lastBar } else { from = selection.firstBar }
        }
        Task { await select(request: Self.barsRequest(from, to), gesture: gesture) }
    }

    /// Whole bars, as music-core's `select` takes them.
    static func barsRequest(_ first: Int, _ last: Int) -> String {
        "{\"bars\": {\"first\": \(first), \"last\": \(last)}}"
    }

    /// Selects through music-core; `step` false for a selection the player did not make now (the resume point, Undo);
    /// `picked` for notes picked one by one (v0.6.2, PlaceSelection.swift), which the selection then names; `replaces` for
    /// a new selection in place of the one there was (a replace with «Вернуть»).
    func select(request: String, gesture: String? = nil, step: Bool = true, picked: Bool = false, replaces: Bool = false) async {
        guard let piece else { return }
        // Refused (#601 H 11): the band the page kept showing goes back to the selection there is, never clipped.
        guard await selectionModel.select(in: piece.id, request: request, gesture: gesture, step: step, picked: picked, replaces: replaces) else {
            await showSelection()
            return
        }
        await showSelection()
        focusModel.updatePlayRange()
        if focusModel.focused {
            await focusModel.engraveCard()
            await focusModel.updateVersion()
        }
    }

    /// A passage selected as a tap selects it, for Expand's ‹ › and the marks gone to (`FocusScore`, `MarksScore`).
    func selectPassage(from start: Double, to end: Double) async {
        await select(start, end)
    }

    /// Takes the selection away: ✕, Escape, or a hold outside it (`gesture`, #511 2.1); `step` false for Undo.
    func clearSelection(gesture: String? = nil, step: Bool = true) {
        guard selectionModel.selection != nil else { return }
        if step { selectionModel.record(from: selectionModel.selection, to: nil, gesture: gesture) }
        // Nothing to lift: focus goes with the selection.
        focusModel.leave()
        selectionModel.answered(nil)
        Task {
            await showSelection()
            focusModel.updatePlayRange()
        }
    }

    /// A passage selected, and brought into view.
    func showSpan(_ span: Range<Double>) {
        Task {
            await select(span.lowerBound, span.upperBound)
            await scorePage.send(.reveal, ["start": span.lowerBound])
        }
    }

    func applyBeats() async {
        guard shown else { return }
        await scorePage.send(.beats, ["lines": beatLines])
    }

    /// Draws the band over the selection, and says which own phrase it is or is a part of, whose parts' letters the page shows.
    func showSelection() async {
        guard shown else { return }
        var band: Any = NSNull()
        if let selection = selectionModel.selection {
            var drawn: [String: Any] = ["start": selection.onset, "end": selection.end, "startLabel": text["selection.handleStart"], "endLabel": text["selection.handleEnd"]]
            if let picked = selection.picked { drawn["picked"] = picked }
            if let phrase = selectionModel.phrases?.place(selected: selection.onset..<selection.end) { drawn["phrase"] = phrase.unit.number }
            band = drawn
        }
        await scorePage.send(.select, band)
    }

    // MARK: - Undo and Redo (#511 section 11): the steps and the selecting are SelectionModel's, what follows the root's

    /// Undo of the selection (the Selection row, the Pencil's ring, ⌘Z, «Вернуть»): the selection before the last step,
    /// selected again exactly; the score neither scrolls nor zooms.
    func undoSelection() {
        guard let step = selectionModel.undo() else { return }
        Task { await restore(step.before) }
    }

    /// Redo of the selection (the Selection row, ⇧⌘Z).
    func redoSelection() {
        guard let step = selectionModel.redo() else { return }
        Task { await restore(step.after) }
    }

    /// A gesture cancelled after its hold took the selection away: the selection comes back and no step stays.
    func revertGesture(_ gesture: String) {
        guard let step = selectionModel.revert(gesture) else { return }
        Task { await restore(step.before) }
    }

    private func restore(_ span: SelectionSpan?) async {
        guard let span else {
            clearSelection(step: false)
            return
        }
        await select(request: span.request, step: false, picked: span.picked != nil)
    }
}
