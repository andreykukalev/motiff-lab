import Foundation

/// The sign of a labelled place on the sheet (kit «Полка», «Метки приёмов»; canvas T-01, T-02; decision record 0044):
/// where the place lies, the words the sign shows and what a screen reader says of it.
struct ScoreLabelMark: Equatable, Sendable {
    let place: Range<Double>
    let text: String
    let spoken: String

    /// The sign as the page takes it (`labelMarks`, Scripts/score/page-sign-marks.ts `PageLabelMark`).
    var fields: [String: Any] {
        ["onset": place.lowerBound, "end": place.upperBound, "text": text, "label": spoken]
    }
}

/// What the labels' signs ask of the score they stand on: its page and the piece on it. ScoreController is it.
@MainActor
protocol LabelSignsScore: AnyObject {
    /// The score's page, the one way to its functions (`PageCommand`).
    var scorePage: ScorePage { get }
    /// The piece on the pages; nil while none is.
    var piece: OpenPiece? { get }
}

/// The signs of the labels of приёмы, which the page draws over the notes above each labelled place's start
/// (`Scripts/score/ipad-page/page-labels.ts`), never engraving them again. They stand only on the piece's working
/// notes, as the phrases' signs do: none on a view only shown (`OpenPiece.shownOnly`). A tap on a sign is told to the
/// piece's screen (`signTapped`), which opens the label's menu; the signs change neither the place nor the labels. The
/// one owner of the signs shown and of where the page drew them; the labels themselves are music-core's.
@MainActor
final class LabelSignsModel: ObservableObject {
    /// The score the signs stand on; set once by it.
    weak var score: LabelSignsScore?
    /// The labelled places' signs the page draws, set by the piece's screen (`show`).
    private(set) var marks: [ScoreLabelMark] = []
    /// Where the page drew the signs, as it told after its last drawing (`labelSpots`).
    @Published private(set) var spots: [LabelSpot] = []
    /// A sign's tap: its place and where the sign is in the web view.
    var signTapped: (@MainActor (Range<Double>, CGRect) -> Void)?

    /// Keeps the labelled places' signs and draws them, when they changed.
    func show(_ marks: [ScoreLabelMark]) {
        guard marks != self.marks else { return }
        self.marks = marks
        Task { await draw() }
    }

    /// A sign touched on the page (`labelMark`) is told to the screen; signs drawn anew (`labelSpots`) change `spots` when
    /// they moved. True for an event of the signs, false for any other.
    func took(_ event: PageEvent) -> Bool {
        switch event {
        case let .labelMark(place, at):
            signTapped?(place, at)
        case .labelSpots(let drawn):
            if drawn != spots { spots = drawn }
        default:
            return false
        }
        return true
    }

    /// The signs drawn as `marks` has them now.
    func draw() async {
        guard let score else { return }
        let shown = score.piece?.shownOnly == false ? marks : []
        await score.scorePage.send(.labelMarks, ["labels": shown.map(\.fields)])
    }
}
