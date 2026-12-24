import XCTest

/// The empty paper round the notes under a finger (kit rules, «Скрыть панели»; PS-15): where it is on the screen, and a
/// touch of it that puts the panels away or brings them back. Whether they are there the probe says (`panels`): put away,
/// they stay in the tree.
@MainActor
struct SheetPaper {
    /// Inside the margin, which is paper for 44 from the screen's edge, clear of the place's edge and the cursor's zone.
    static let margin: CGFloat = 12
    /// The very edge of the screen, where a touch turned the page before 1.26.
    static let edge: CGFloat = 2

    let walk: Walk

    /// A place of the screen, by its points.
    func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        walk.app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
    }

    /// The margin left of the notes, `x` from the screen's edge, half the notes' height down.
    func left(_ x: CGFloat = margin) -> XCUICoordinate {
        let notes = walk.element(id: "ml-notes").frame
        return point(notes.minX + x, notes.midY)
    }

    /// The middle of the gap under one of `bars`, down to the next system, the first of them in view over an open panel:
    /// paper only in portrait, where the gap is wide enough.
    func gap(under bars: [Int]) throws -> XCUICoordinate {
        let notes = try walk.settled(walk.element(id: "ml-notes"), "the notes").frame
        for number in bars where walk.element("такт \(number)").exists {
            let bar = walk.element("такт \(number)").frame
            for next in number + 1...number + 8 where walk.element("такт \(next)").exists {
                let below = walk.element("такт \(next)").frame
                guard below.minY > bar.maxY else { continue }
                let middle = CGPoint(x: bar.midX, y: (bar.maxY + below.minY) / 2)
                if notes.contains(middle) { return point(middle.x, middle.y) }
                break
            }
        }
        throw walk.miss("a gap between two systems under one of the bars \(bars)")
    }

    /// The panels put away by a touch of `paper`, the margin when none is named.
    func hide(_ paper: XCUICoordinate? = nil) throws {
        (paper ?? left()).tap()
        try gone("a touch of the paper")
    }

    /// The panels brought back by a touch of `paper`, the margin when none is named.
    func show(_ paper: XCUICoordinate? = nil) throws {
        (paper ?? left()).tap()
        try there("a touch of the paper")
        walk.pause(0.5)
    }

    func gone(_ after: String) throws {
        try walk.until("the panels away after \(after)") { $0["panels"] == "0" }
    }

    func there(_ after: String) throws {
        try walk.until("the panels there after \(after)") { $0.on("panels") }
    }

    /// The panels as they are a moment after `step`, which does not touch them.
    func stay(away: Bool, after step: String) throws {
        walk.pause(0.5)
        try walk.until("the panels \(away ? "away" : "there") still after \(step)", timeout: 1) { $0["panels"] == (away ? "0" : "1") }
    }
}
