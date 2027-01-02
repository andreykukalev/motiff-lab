import UIKit

/// What the stylus leads instead of writing (behavior.md, 4.11.9; canvas ST-05, ST-08, NE-16; #1302, #1303, #1305, #1434): a new place or
/// the fill of bars, from anywhere while either waits for its movement (`PenState.placing`, `filling`), an edge of the place, taken by its ring at once, and a label's
/// word, once the stylus has held it still for the kit's `label-hold`; moved before that it writes. A finger that writes through the pencil's
/// capsule leads those two alone.
/// It hears the pen's own gesture (InkInput), whose stroke then draws and keeps nothing, and hands the points to the page (`lead`,
/// page-lead.ts), which moves both as it does under a finger, and which alone says whether a word is under it. The eraser takes edges only: held on a word, it rubs out.
@MainActor
final class StylusLead: NSObject {
    enum What: String {
        case edge, label, fill, place
    }

    /// What is led now.
    private(set) var what: What?
    private var hold: Task<Void, Never>?
    /// The stylus has the stroke, not a finger.
    private var byPencil = true
    private weak var score: ScoreController?

    /// Follows the score's pen. Once, as the score is made.
    func follow(_ score: ScoreController) {
        self.score = score
        score.ink.follow(self, #selector(drew(_:)))
    }

    /// Whether a stroke that began at `point`, in the web view, is no stroke: it leads something, or is about to, what waits or, under the stylus, by a ring that shows.
    func takes(_ point: CGPoint, byPencil: Bool = true) -> Bool {
        what != nil || waiting != nil || byPencil && onRing(point)
    }

    /// What the pen's next movement does from anywhere; nil while it writes.
    private var waiting: What? {
        guard let pen = score?.penModel.pen else { return nil }
        return pen.placing ? .place : pen.filling.map { _ in .fill }
    }

    @objc private func drew(_ stroke: InkGesture) {
        guard let point = stroke.samples.last?.point else { return }
        switch stroke.state {
        case .began:
            came(to: point, byPencil: stroke.byPencil)
        case .changed where stroke.byPencil != byPencil:
            // The stylus came over its palm's stroke (InkGesture).
            left(at: point, lifted: false)
            came(to: point)
        case .changed:
            moved(to: point, still: InkSample.isDot(stroke.samples, within: PolkaStylusMeasure.stroke))
        default:
            let dot = InkSample.isDot(stroke.samples, within: PolkaStylusMeasure.stroke)
            left(at: point, lifted: stroke.state == .ended, dot: dot)
        }
    }

    /// The stylus came down: on a ring it leads the edge from here, on a word it may after the hold. A finger leads only what waits.
    func came(to point: CGPoint, byPencil: Bool = true) {
        self.byPencil = byPencil
        guard let score, byPencil || waiting != nil else { return }
        if let waiting {
            take(waiting, at: point)
        } else if onRing(point) {
            take(.edge, at: point)
        } else if score.penModel.tool != .eraser, onWord(point) {
            hold = Task { [weak self] in
                try? await Task.sleep(for: .seconds(PolkaBehavior.labelHold))
                if !Task.isCancelled { await self?.takeWord(at: point) }
            }
        }
    }

    /// It moved; `still` while it has not left the point it came to: past it, before the hold is over, it writes.
    func moved(to point: CGPoint, still: Bool) {
        if let what {
            tell("move", point, of: what)
        } else if !still {
            hold?.cancel()
        }
    }

    /// It lifted, or the iPad took the touch back: what was led goes where it is, or back, and so does a fill whose `dot` took the panels away.
    func left(at point: CGPoint, lifted: Bool, dot: Bool = false) {
        hold?.cancel()
        guard let what else { return }
        // A fill or a place called off meanwhile (its ×) does nothing.
        let calledOff = (what == .fill || what == .place) && waiting != what
        self.what = nil
        guard lifted, !calledOff else { return tell("cancel", point, of: what) }
        guard dot, what == .fill, let score, score.stylus.panel.stands else { return tell("up", point, of: what) }
        Task { [self, byPencil] in
            let away = await score.stylus.takesAway(score.webView.pagePoint(point), byPencil: byPencil)
            tell(away ? "cancel" : "up", point, of: what)
        }
    }

    /// Held long enough by a word: the page takes it, or none is just under the stylus, whose stroke then goes on. One that moved or
    /// lifted before the page answered writes, or has opened the palette, and the word goes back.
    private func takeWord(at point: CGPoint) async {
        guard let score, (try? await score.scorePage.call(.lead, step("down", of: .label, at: point))) as? Bool == true else { return }
        if Task.isCancelled || score.stylus.palette.took {
            score.scorePage.post(.lead, step("cancel", of: .label, at: point))
        } else {
            leads(.label)
        }
    }

    /// On a ring, which Swift shows and knows, or with what waits for the movement: led from here.
    private func take(_ what: What, at point: CGPoint) {
        if what == .fill { score?.stylus.showDrawings() }
        leads(what)
        tell("down", point, of: what)
    }

    /// The stylus has it from here: what it drew so far goes.
    private func leads(_ what: What) {
        self.what = what
        score?.ink.letGo()
        score?.stylus.leads()
    }

    /// Told in order and not waited for, as the stylus moves many times a second.
    private func tell(_ name: String, _ point: CGPoint, of what: What) {
        guard let score else { return }
        score.scorePage.post(.lead, step(name, of: what, at: point))
    }

    private func step(_ name: String, of what: What, at point: CGPoint) -> [String: Any] {
        let at = score?.webView.pagePoint(point) ?? [:]
        var led: [String: Any] = ["what": what.rawValue, "step": name, "x": at["x"] ?? 0, "y": at["y"] ?? 0]
        if what == .fill { led["colour"] = score?.penModel.pen.filling?.pageName }
        return led
    }

    private func onRing(_ point: CGPoint) -> Bool {
        guard let score, score.placeHandles else { return false }
        let reach = PolkaStylusMeasure.edge / 2
        return score.ink.handles().contains { abs($0.x - point.x) <= reach && abs($0.y - point.y) <= reach }
    }

    /// Whether a word may be there: on the label's touch target, which is larger than the word.
    private func onWord(_ point: CGPoint) -> Bool {
        guard let score else { return false }
        return score.labelSigns.spots.contains { score.inView($0.target).contains(point) }
    }
}
