import Foundation

/// The pen's own steps on one sheet, the notes or a PDF's pages, for Undo and Redo (#521 9, #533 9): the history, the line of
/// each change in the journal on the iPad while the piece is open (#1300), and who is told of it. What a step does to the marks
/// is its owner's (PenModel, PdfPen).
@MainActor
final class PenSteps {
    private var history = InkHistory()
    /// The steps on the disk; nil before the sheet opens for writing.
    private var journal: InkJournal?
    /// What can be taken back or done again is another.
    var changed: () -> Void = {}
    /// A step was made, or one was taken back or done again: the margin shows «назад» (SheetStylus), and VoiceOver says it.
    var stepped: (InkStep.Kind, InkHistory.Move) -> Void = { _, _ in }

    /// The steps are here, and kept on the disk.
    var isOpen: Bool { journal != nil }
    var canUndo: Bool { history.canUndo }
    var canRedo: Bool { history.canRedo }
    /// The step `takeBack` would take, and the one `doAgain` would do.
    var last: InkStep? { history.done.last }
    var next: InkStep? { history.undone.last }

    /// Goes on with the steps `journal` kept of the piece, those the piece still shows, whose strokes are `present`, and keeps them
    /// there from now on.
    func open(_ journal: InkJournal, with present: Set<String>) async {
        history = await journal.open(with: present)
        self.journal = journal
        changed()
    }

    /// Another piece had the file of the steps meanwhile: this one's go on in it, those of the piece before gone from there.
    func goOn() { journal?.goOn(with: history) }

    /// Keeps a step that changed something.
    func record(_ step: InkStep) {
        guard !step.isEmpty else { return }
        history.record(step)
        moved(step, .step(step))
    }

    /// The last step taken back; its owner then changes the marks.
    func takeBack() { moved(history.undo(), .back) }

    /// The step taken back last done again; its owner then changes the marks.
    func doAgain() { moved(history.redo(), .again) }

    private func moved(_ step: InkStep?, _ line: InkJournal.Line) {
        journal?.add(line)
        changed()
        if let step { stepped(step.kind, line.move) }
    }
}
