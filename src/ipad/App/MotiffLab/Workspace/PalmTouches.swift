import UIKit

/// What a touch of the sheet chose on the notes, as it may be the palm's beside the stylus (canvas ST-01;
/// design/polka/behavior.ru.md, 4.11.9). Each event of the page comes here first (`takes`): while the hand rests beside the
/// stylus a touch chooses nothing, and before that how the place stood is told to the hand (`StylusHand.did`), which puts it
/// back should the stylus come at once. Only what the page's own touches do: a place chosen by a button stays.
@MainActor
final class PalmTouches: NSObject {
    private let hand: StylusHand
    /// The score whose place it is; set once, by the stylus that holds this.
    weak var score: ScoreController?
    /// How the cursor stands before a touch chooses a place over the ticks (nil where they are not known); the answer brings
    /// it back, true for with the place before. Set by the piece's screen.
    var cursorStands: (Range<Double>?) -> @MainActor (Bool) -> Void = { _ in { _ in } }
    /// The gesture whose first change of the place the hand was told: the rest of its changes are the same act.
    private var gesture: String?

    init(hand: StylusHand) {
        self.hand = hand
        super.init()
    }

    /// Follows the sheet's scroll and pinch: one a touch began just before the stylus, and still makes, is put back; one it
    /// lifted from is a finger's own and stays.
    func follow(_ sheet: UIScrollView) {
        for gesture in [sheet.panGestureRecognizer, sheet.pinchGestureRecognizer].compactMap({ $0 }) {
            gesture.addTarget(self, action: #selector(moves(_:)))
        }
    }

    @objc private func moves(_ gesture: UIGestureRecognizer) {
        guard let sheet = gesture.view as? UIScrollView else { return }
        switch gesture.state {
        case .began:
            let (scale, offset) = (sheet.zoomScale, sheet.contentOffset)
            hand.did { [weak sheet] in
                if sheet?.zoomScale != scale { sheet?.setZoomScale(scale, animated: false) }
                sheet?.setContentOffset(offset, animated: false)
            }
        case .ended:
            hand.stays()
        default:
            break
        }
    }

    /// Whether the event is the palm's and nothing more is to be done with it. A sign's press while the hand rests is the
    /// stylus's own (`ScoreStylus.wrote` asks the page for it), and stays.
    func takes(_ event: PageEvent) -> Bool {
        switch event {
        case .chosen(let chosen, _, _) where chosen["led"] as? Bool == true:
            // The stylus itself moved the edge (StylusLead).
            return false
        case let .chosen(chosen, start, end):
            return chooses(start..<max(end, start), gesture: chosen["gesture"] as? String)
        case let .bar(start, end):
            return chooses(start..<max(end, start), gesture: nil)
        case .cleared(let gesture):
            return chooses(nil, gesture: gesture)
        case .picked(_, let picked):
            return chooses(nil, gesture: picked["gesture"] as? String)
        case .phraseMark, .partMark, .placeMark, .labelMark:
            if !hand.rests { _ = chooses(nil, gesture: nil) }
            return false
        default:
            return false
        }
    }

    /// A touch chooses a place, or takes it away: refused while the hand rests, the band drawn again as the place is; else the
    /// hand is told how the place stood before the gesture.
    private func chooses(_ place: Range<Double>?, gesture: String?) -> Bool {
        guard let score else { return false }
        if hand.rests {
            Task { await score.showSelection() }
            return true
        }
        if gesture == nil || gesture != self.gesture { hand.did(putsBack(place, on: score)) }
        self.gesture = gesture
        return false
    }

    /// What puts the place back as it stands now, before `place` is chosen, and the cursor with it, no step of the selection's
    /// history left. What the touch chose may still be on its way through music-core and the page: it lands first.
    private func putsBack(_ place: Range<Double>?, on score: ScoreController) -> @MainActor () -> Void {
        let steps = score.selectionModel.steps
        let chosen = SelectionSpan(score.selectionModel.selection)
        let cursor = cursorStands(place)
        return { [weak score] in
            Task { [weak score] in
                await MusicCore.run {}
                await score?.showSelection()
                guard let score else { return }
                guard score.selectionModel.takeBack(to: steps) else { return cursor(false) }
                cursor(true)
                await score.restore(chosen)
                score.focusModel.updatePlayRange()
            }
        }
    }
}
