import Foundation

/// ScoreController's side of the marks (`MarksScore`, v1.6 i-10b; MarksModel changes and draws them, the bookmarks, the
/// margin notes, the layers and what the page hides): what the marks may not read themselves (Check's drawer, the
/// device's appearance), the versions drawn again, and the pen's and Check's calls into the marks (`PenScore`,
/// `CheckScore`), which name no Marks model.
extension ScoreController {
    var checkDrawerOpen: Bool { checkModel.drawerOpen }

    var slate: Bool { DeviceSettings.shared["appearance.theme"] == "slate" }

    func drawVersions() async {
        await sourcesModel.drawVersions()
    }

    func applyLayers() async {
        await marksModel.applyLayers()
    }

    func changeMarks(_ piece: Int32, _ call: PieceCore.Call, _ request: [String: Any], draws: Bool) async {
        await marksModel.changeMarks(piece, call, request, draws: draws)
    }

    /// The musician's own fingers as the marks have them (`PenScore`: a change of them is made against these).
    var ownFingers: [String: Int] { marksModel.marks.fingers }

    /// Sets the musician's own fingers as `change` says (`fingering.remove` for each finger taken away, then one
    /// `fingering.set` with the list), tells the page, which draws them over the notes as they are, and saves the project
    /// (`PenScore`: the Pen's Undo and Redo send their steps here). Changes the marks' fingers.
    func changeFingers(_ change: FingerChange) async {
        guard let piece else { return }
        let set = change.set
        for (index, id) in change.removed.enumerated() {
            await marksModel.changeMarks(piece.id, .fingeringRemove, ["noteId": id], draws: set.isEmpty && index == change.removed.count - 1)
        }
        if !set.isEmpty { await marksModel.changeMarks(piece.id, .fingeringSet, ["fingers": set.map(\.fields)], draws: true) }
        await fingering.sendNow()
        if let file = piece.file { try? await ProjectFiles.save(piece: piece.id, to: file) }
    }
}
