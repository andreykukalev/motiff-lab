import XCTest
@testable import MotiffLab

/// The one door to open next (v1.15 doors, part 4, E-doors-11): filled only once the selection has sounded whole, the
/// first door not yet opened for it; a new selection starts over.
@MainActor
final class DoorPathTests: XCTestCase {
    private let span = 1920.0..<3840.0

    private func heard(_ ticks: [Double], playing: Bool = true) -> Bool {
        var hearing = WholeHearing(span)
        for tick in ticks { hearing.hear(tick, playing: playing) }
        return hearing.heard
    }

    func testASpanIsHeardWholeFromItsStartToItsEnd() {
        XCTAssertTrue(heard(stride(from: 1920.0, through: 3800, by: 30).map { $0 }), "played from its start to its end")
        XCTAssertFalse(heard(stride(from: 1920.0, through: 3000, by: 30).map { $0 }), "stopped half way")
        XCTAssertFalse(heard(stride(from: 2500.0, through: 3800, by: 30).map { $0 }), "begun in its middle")
        XCTAssertFalse(heard(stride(from: 1920.0, through: 3800, by: 30).map { $0 }, playing: false), "not playing")
        XCTAssertTrue(heard([1930, 2500, 3200, 3690, 1950]), "Цикл came round from its end to its start")
        XCTAssertTrue(heard([2600, 3700, 1925, 2800, 3750]), "begun in its middle, then round once whole")
        XCTAssertFalse(heard([1930, 2500, 2300, 3000, 3750]), "moved back by hand half way: listening starts over")
        XCTAssertTrue(heard([1930, 2900, 3900]), "played on past its end")
    }

    func testTheFirstDoorNotOpenedIsFilledOnceHeard() {
        let doors: [SelectionActions.Action] = [.howToPlay, .understand, .own, .next]
        XCTAssertNil(DoorPath.emphasised(doors, heard: false, opened: []), "nothing before the selection sounded whole")
        XCTAssertEqual(DoorPath.emphasised(doors, heard: true, opened: []), .howToPlay)
        XCTAssertEqual(DoorPath.emphasised(doors, heard: true, opened: [.howToPlay, .own]), .understand)
        XCTAssertNil(DoorPath.emphasised(doors, heard: true, opened: Set(doors)), "every door opened")
    }

    func testANewSelectionStartsOver() {
        let path = DoorPath()
        let selection = ScoreSelection(onset: span.lowerBound, end: span.upperBound, firstBar: 5, lastBar: 8)
        path.start(selection)
        for tick in stride(from: 1920.0, through: 3800, by: 30) { path.hear(tick, playing: true) }
        path.open(.howToPlay)
        XCTAssertTrue(path.heard)
        XCTAssertEqual(path.opened, [.howToPlay])
        path.start(selection)
        XCTAssertTrue(path.heard, "the same selection told again keeps its path")
        path.start(ScoreSelection(onset: 3840, end: 5760, firstBar: 9, lastBar: 12))
        XCTAssertFalse(path.heard, "a new selection: not heard yet")
        XCTAssertEqual(path.opened, [], "and no door opened for it")
    }
}
