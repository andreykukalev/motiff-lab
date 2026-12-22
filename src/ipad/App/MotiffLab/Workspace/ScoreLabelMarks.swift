import Foundation

/// The sign of a labelled place on the sheet (kit «Полка», «Метки приёмов»; canvas T-01, T-02; decision record 0044):
/// where the place lies, the words the sign shows and what a screen reader says of it.
struct ScoreLabelMark: Equatable, Sendable {
    let place: Range<Double>
    let text: String
    let spoken: String

    /// The sign as the page takes it (`labelMarks`, Scripts/score/page-contract.ts `PageLabelMark`).
    var fields: [String: Any] {
        ["onset": place.lowerBound, "end": place.upperBound, "text": text, "label": spoken]
    }
}

/// The signs of the labels of приёмы, which the page draws over the notes above each labelled place's start
/// (`Scripts/score/ipad-page/page-labels.ts`), never engraving them again. They stand only on the piece's working
/// notes, as the phrases' signs do: none on a view only shown (`OpenPiece.shownOnly`). A tap on a sign is told to the
/// piece's screen (`labelTapped`), which opens the label's menu; the signs change neither the place nor the labels.
extension ScoreController {
    /// Keeps the labelled places' signs and draws them, when they changed.
    func showLabelMarks(_ marks: [ScoreLabelMark]) {
        guard marks != labelMarks else { return }
        labelMarks = marks
        Task { await drawLabelMarks() }
    }

    /// The signs drawn as `labelMarks` has them now.
    func drawLabelMarks() async {
        let shown = piece?.shownOnly == false ? labelMarks : []
        await scorePage.send(.labelMarks, ["labels": shown.map(\.fields)])
    }
}
