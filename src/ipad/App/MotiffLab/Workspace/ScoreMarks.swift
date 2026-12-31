import Foundation

/// ScoreController's side of the marks (`MarksScore`, v1.6 i-10b; MarksModel changes and draws them, the bookmarks, the
/// margin notes, the layers and what the page hides): what the marks may not read themselves (Check's drawer), the
/// versions drawn again, and the pen's and Check's calls into the marks (`PenScore`, `CheckScore`), which name no Marks
/// model.
extension ScoreController {
    var checkDrawerOpen: Bool { checkModel.drawerOpen }

    func drawVersions() async {
        await sourcesModel.drawVersions()
    }

    /// A note in words begun over the ticks («Заметка» of the stylus' palette, a bar's action for VoiceOver): on the piece's written notes
    /// alone; on a piece opened only to read its screen says why there is none. Opens it in the marks (`NoteDesk`).
    func startNote(over ticks: Range<Double>) {
        guard let piece, !piece.shownOnly, penRefusal == nil, piece.triesChange() else { return }
        marksModel.desk.start(over: ticks)
    }

    func applyLayers() async {
        await marksModel.applyLayers()
    }

    @discardableResult
    func changeMarks(_ piece: Int32, _ call: PieceCore.Call, _ request: [String: Any], draws: Bool) async -> Bool {
        await marksModel.changeMarks(piece, call, request, draws: draws)
    }

    /// The musician's own fingers as the marks have them (`FingerScore`: a change of them is made against these).
    var ownFingers: [String: Int] { marksModel.marks.fingers }

    /// Sets the musician's own fingers as `change` says (`fingering.remove` for each finger taken away, then one
    /// `fingering.set` with the list), tells the page, which draws them over the notes as they are
    /// (`FingerScore`). Changes the marks' fingers.
    func changeFingers(_ change: FingerChange) async {
        guard let piece else { return }
        let set = change.set
        for (index, id) in change.removed.enumerated() {
            await marksModel.changeMarks(piece.id, .fingeringRemove, ["noteId": id], draws: set.isEmpty && index == change.removed.count - 1)
        }
        if !set.isEmpty { await marksModel.changeMarks(piece.id, .fingeringSet, ["fingers": set.map(\.fields)], draws: true) }
        await fingering.sendNow()
    }
}
