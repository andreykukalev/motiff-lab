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
}

extension ScoreController {
    /// A mark on the score tapped: a bookmark goes there, a margin note opens, a Check flag shows its bar, a bar's «сыграл иначе» is set or taken off (ClosedNotes.swift), a version's or a
    /// draft's marker opens its card, a phrase's number or a part's letter selects it, the pencil's boundary tool edits a boundary
    /// (ScorePhraseMarks.swift), the sign of a place's labels is told to its screen (ScoreLabelMarks.swift), a digit of the fingering opens the pad.
    func markTapped(_ event: PageEvent) {
        switch event {
        case .bookmark(let id):
            marksModel.goToBookmark(id)
        case .noteMarker(let id):
            marksModel.openNote(id)
        case .checkFlag(let bar):
            checkModel.showCheckBar(bar)
            checkPicked?(bar)
        case .differBar(let bar):
            toggleDiffers(bar)
        case .phraseMark(let number):
            pickPhrase(number)
        case let .partMark(phrase, part):
            pickPart(part, of: phrase)
        case let .labelMark(place, at):
            labelTapped?(place, at)
        case let .phraseBoundary(at, remove):
            editBoundary(remove ? .remove(at) : .set(at))
        case let .phraseMoved(from, to):
            editBoundary(.move(from: from, to: to))
        case let .finger(id, left, bottom, _):
            // A digit of the fingering or a notehead (v1.10): the 1–5 pad at it (ScoreFingering.swift).
            pickFinger(id, at: CGPoint(x: left, y: bottom))
        default:
            pickMarker(event)
        }
    }
}
