import Foundation

/// ScoreController's part of the versions on the score (`SourcesScore`, v1.6 i-10; SourcesModel draws and acts on them):
/// whether extra information of a kind shows, Check read again after a version is added, a version's bar heard and the
/// way from a marker to Sources.
extension ScoreController {
    func extraShown(_ kind: String) -> Bool {
        marksModel.extraShown(kind)
    }

    func loadCheck(in piece: Int32) async {
        await checkModel.load(in: piece)
    }

    func hear(version id: String, over span: Range<Double>) {
        guard let piece else { return }
        Task {
            guard let notes = await focusModel.versionNotes(of: id, in: piece.id, moved: semitonesShown) else { return }
            hearNotes?(notes, span)
        }
    }

    func openSources(atBar bar: Int) {
        versionPicked?(bar)
    }
}
