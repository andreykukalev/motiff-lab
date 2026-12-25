import Combine
import UIKit
import WebKit

/// The stylus on the notes (kit «Полка»: canvas ST-01; design/polka/behavior.ru.md, 4.11.9). It has no modes: it writes from
/// its first touch wherever the notes are open for writing, with the last tool, the panels shown or away, and the finger does
/// all the rest. A type of its own that the controller holds (`ScoreController.stylus`): it decides whether the notes are open
/// for writing (`opens`, the one writer of `PenModel.penOn`, which who takes a touch follows: InputRules), hands what was
/// written to the pen in the page's pixels, tells a dot from a press of a sign, and knows what the hand did just before
/// (`hand`).
@MainActor
final class ScoreStylus {
    /// The hand beside the stylus: what it does on the sheet is put back when the stylus comes at once after it.
    let hand = StylusHand()
    /// What the hand's touches chose on the notes, asked of every event of the page first.
    private(set) lazy var palm = PalmTouches(hand: hand)
    /// The score written on; set once, by the controller that holds this.
    private weak var score: ScoreController?
    private var following: Set<AnyCancellable> = []

    /// Follows the score: its pen's strokes, and all that opens and closes the notes for writing. Once, as the score is made.
    func follow(_ score: ScoreController) {
        self.score = score
        palm.score = score
        palm.follow(score.webView.scrollView)
        // The stylus always comes writing: nothing on the screen shows yet that the eraser or the bars' colour is in hand.
        score.penModel.pen.leaveColourBars()
        score.penModel.pen.writeOnChoosing()
        let ink = score.ink
        ink.style = { [weak self] _ in self?.liveStyle }
        ink.ended = { [weak self] samples in self?.wrote(samples) }
        ink.rubs = { [weak score] in score?.penModel.tool == .eraser }
        ink.rubbed = { [weak self] points, lifted in self?.rubbed(points, lifted: lifted) }
        ink.penDown = { [weak self] down in self?.pressed(down) }
        // Read on the next turn of the main queue, once the change each tells of is made.
        Publishers.MergeMany(
            score.$shown.map { _ in }.eraseToAnyPublisher(), score.focusModel.$focused.map { _ in }.eraseToAnyPublisher(),
            score.keyModel.objectWillChange.map { _ in }.eraseToAnyPublisher(), score.phraseSigns.$tool.map { _ in }.eraseToAnyPublisher(),
            score.fingering.model.$taking.map { _ in }.eraseToAnyPublisher()
        )
        .receive(on: DispatchQueue.main).sink { [weak self] _ in self?.look() }.store(in: &following)
    }

    /// Whether the notes are open for writing. Not while they are covered, or shown large, or read at sight; not on notes that
    /// are not the written ones (a draft, another source's, another key); nor while the app waits for a place to be shown (a
    /// phrase's boundary, a note for a finger's digit). There the stylus does what a finger does.
    var opens: Bool {
        guard let score, score.shown, let piece = score.piece, !piece.shownOnly, piece.draft == nil else { return false }
        return score.penRefusal == nil && !score.covered && !score.concertWanted && !score.focusModel.focused && !score.phraseSigns.tool
            && score.fingering.model.taking == nil
    }

    /// Looks again whether the stylus writes (`opens`), and turns the pen on or off as it does.
    func look() {
        guard let pen = score?.penModel, pen.penOn != opens else { return }
        pen.penOn = opens
    }

    /// The stylus came to the sheet (`down`) or left it: the page stands and hears no hand meanwhile (#521 10; page-sounding.ts
    /// `writing`), and what the hand did just before is put back.
    private func pressed(_ down: Bool) {
        hand.stylus(down: down)
        guard let score, score.shown else { return }
        Task { await score.scorePage.send(.writing, ["on": down]) }
    }

    /// A stroke written, its points in the web view's coordinates: in the page's pixels, then kept as a mark, in the margins
    /// too (`anchorMark` and `placeMark` in pencil-marks.ts). Lifted where it came down on a sign (the page's `pressSign`), it
    /// pressed the sign and leaves nothing. The stroke stays over the page until the page draws it as kept, and drawings hidden
    /// in the notes show again with it.
    func wrote(_ samples: [InkSample]) {
        guard let score, let piece = score.piece, score.shown, !samples.isEmpty else {
            score?.ink.live.dropOldest()
            return
        }
        let points: [[String: Double]] = samples.map { sample in
            var point = pagePoint(sample.point)
            point["pressure"] = sample.pressure
            return point
        }
        let dot = InkSample.isDot(samples, within: PolkaStylusMeasure.stroke) ? points.first : nil
        score.penModel.keep(points, in: piece.id, unless: { [weak score] in
            if let dot, (try? await score?.scorePage.call(.pressSign, dot)) as? Bool == true { return true }
            if score?.marksModel.hiddenLayers.contains("ink") == true { score?.marksModel.showLayers(["ink"], true) }
            return false
        }, then: { [weak score] in score?.ink.live.dropOldest() })
    }

    /// The eraser moved (InkInput, BUG-05): its points go to the pen in the page's pixels (PenModel.rub).
    private func rubbed(_ points: [CGPoint], lifted: Bool) {
        score?.penModel.rub(points.map(pagePoint), lifted: lifted, in: score?.piece?.id)
    }

    /// A point of the web view in the page's pixels, as the page measures its bars and marks.
    private func pagePoint(_ point: CGPoint) -> [String: Double] {
        guard let web = score?.webView else { return [:] }
        let zoom = max(web.scrollView.zoomScale, 0.01)
        let inPage = web.scrollView.convert(point, from: web)
        return ["x": inPage.x / zoom, "y": inPage.y / zoom]
    }

    /// How the stroke beginning now looks while it is written, at the page's zoom and in its colours (PenModel.liveStyle).
    private var liveStyle: LiveInkView.Style? {
        guard let score else { return nil }
        let web = score.webView
        return score.penModel.liveStyle(zoom: web.scrollView.zoomScale, staffSpace: score.staffSpace, origin: web.scrollView.convert(CGPoint.zero, to: web))
    }
}
