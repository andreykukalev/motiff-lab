import Foundation

/// A bar as the page drew it, read from its frames of every bar (`motiff.frames`, pencil-marks.ts `BarFrame`: tick, left,
/// right, top, bottom in the document's pixels, and `line`, the system), for VoiceOver's bars in view and the line at the
/// cursor: where it starts, the system it is on, and its frame: in the notes' view now (`all`), or in
/// the document's pixels, which a scroll or a zoom leaves as they are (`drawn`).
struct PolkaPieceBarFrame: Equatable {
    let tick: Double
    let line: Int?
    let frame: CGRect

    /// Every bar of the `score` in the notes' view; none before the page has drawn them.
    @MainActor
    static func all(in score: ScoreController) async -> [PolkaPieceBarFrame] {
        await drawn(in: score).map { PolkaPieceBarFrame(tick: $0.tick, line: $0.line, frame: score.inView($0.frame)) }
    }

    /// Every bar of the `score` in the document's pixels; none before the page has drawn them.
    @MainActor
    static func drawn(in score: ScoreController) async -> [PolkaPieceBarFrame] {
        guard let frames = try? await score.scorePage.call(.frames) as? [[String: Any]] else { return [] }
        return frames.compactMap(PolkaPieceBarFrame.init)
    }
}

extension PolkaPieceBarFrame {
    /// A bar as a page answers it, in that page's pixels; nil for anything else.
    init?(_ answer: [String: Any]) {
        func number(_ key: String) -> CGFloat? { (answer[key] as? NSNumber).map { CGFloat($0.doubleValue) } }
        guard let tick = (answer["tick"] as? NSNumber)?.doubleValue, let left = number("left"), let right = number("right"),
              let top = number("top"), let bottom = number("bottom") else { return nil }
        self.init(tick: tick, line: (answer["line"] as? NSNumber)?.intValue, frame: CGRect(x: left, y: top, width: right - left, height: bottom - top))
    }
}
