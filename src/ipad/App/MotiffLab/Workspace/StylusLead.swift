import UIKit

/// What the stylus leads instead of writing (behavior.md, 4.11.9; canvas ST-05, ST-08, NE-16; #1302, #1303, #1434): the fill of bars,
/// from anywhere while it waits for its movement (`PenState.filling`), an edge of the place, taken by its ring at once, and a label's
/// word, once the stylus has held it still for the kit's `label-hold`; moved before that it writes.
/// It hears the pen's own gesture (InkInput), whose stroke then draws and keeps nothing, and hands the points to the page (`lead`,
/// page-lead.ts), which moves both as it does under a finger. The eraser takes edges only: held on a word, it rubs out.
@MainActor
final class StylusLead: NSObject {
    enum What: String {
        case edge, label, fill
    }

    /// What is led now.
    private(set) var what: What?
    private var hold: Task<Void, Never>?
    private weak var score: ScoreController?

    /// Follows the score's pen. Once, as the score is made.
    func follow(_ score: ScoreController) {
        self.score = score
        score.ink.follow(self, #selector(drew(_:)))
    }

    /// Whether a stroke that began at `point`, in the web view, is no stroke: it leads something, or is about to, a fill or by a ring that shows.
    func takes(_ point: CGPoint) -> Bool {
        what != nil || filling != nil || onRing(point)
    }

    private var filling: BarFill? { score?.penModel.pen.filling }

    @objc private func drew(_ stroke: InkGesture) {
        guard let point = stroke.samples.last?.point else { return }
        switch stroke.state {
        case .began:
            if stroke.byPencil { came(to: point) }
        case .changed:
            moved(to: point, still: InkSample.isDot(stroke.samples, within: PolkaStylusMeasure.stroke))
        default:
            left(at: point, lifted: stroke.state == .ended)
        }
    }

    /// The stylus came down: on a ring it leads the edge from here, on a word it may after the hold.
    func came(to point: CGPoint) {
        guard let score else { return }
        if filling != nil {
            lead(.fill, from: point)
        } else if onRing(point) {
            lead(.edge, from: point)
        } else if score.penModel.tool != .eraser, onWord(point) {
            hold = Task { [weak self] in
                try? await Task.sleep(for: .seconds(PolkaBehavior.labelHold))
                if !Task.isCancelled { self?.lead(.label, from: point) }
            }
        }
    }

    /// It moved; `still` while it has not left the point it came to: past it, before the hold is over, it writes.
    func moved(to point: CGPoint, still: Bool) {
        if what != nil {
            tell("move", point)
        } else if !still {
            hold?.cancel()
        }
    }

    /// It lifted, or the iPad took the touch back: what was led goes where it is, or back.
    func left(at point: CGPoint, lifted: Bool) {
        hold?.cancel()
        // A fill called off meanwhile (its ×) fills nothing.
        tell(lifted && (what != .fill || filling != nil) ? "up" : "cancel", point)
        what = nil
    }

    /// The stylus has it from here: what it drew so far goes.
    private func lead(_ what: What, from point: CGPoint) {
        self.what = what
        score?.ink.letGo()
        score?.stylus.leads()
        tell("down", point)
    }

    /// Told in order and not waited for, as the stylus moves many times a second.
    private func tell(_ step: String, _ point: CGPoint) {
        guard let score, let what else { return }
        let at = score.webView.pagePoint(point)
        var led: [String: Any] = ["what": what.rawValue, "step": step, "x": at["x"] ?? 0, "y": at["y"] ?? 0]
        if what == .fill { led["colour"] = filling?.pageName }
        score.scorePage.post(.lead, led)
    }

    private func onRing(_ point: CGPoint) -> Bool {
        guard let score, score.placeHandles else { return false }
        let reach = PolkaStylusMeasure.edge / 2
        return score.ink.handles().contains { abs($0.x - point.x) <= reach && abs($0.y - point.y) <= reach }
    }

    private func onWord(_ point: CGPoint) -> Bool {
        guard let score else { return false }
        return score.labelSigns.spots.contains { score.inView($0.target).contains(point) }
    }
}
