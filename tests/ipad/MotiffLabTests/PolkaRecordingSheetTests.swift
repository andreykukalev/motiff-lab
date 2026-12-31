import XCTest
@testable import MotiffLab

/// How a recording's wave moves (kit rules, «Запись: подбор на слух»; canvas ZV-01, ZV-40; `PolkaRecordingSheet`): it goes with the sound
/// until the musician moves it, and stays where it is as its rows are laid out anew.
@MainActor
final class PolkaRecordingSheetTests: XCTestCase {
    private let view = CGSize(width: 1_194, height: 600)

    /// A sheet of 2:54 on a landscape screen, its scroll view laid out.
    private func sheet() -> (PolkaRecordingSheet, UIScrollView) {
        let sheet = PolkaRecordingSheet()
        let scroll = UIScrollView(frame: CGRect(origin: .zero, size: view))
        sheet.watch(scroll)
        lay(sheet, scroll, cursor: 0)
        return (sheet, scroll)
    }

    /// The rows as the screen lays them out at the sheet's scale.
    private func lay(_ sheet: PolkaRecordingSheet, _ scroll: UIScrollView, cursor: Int) {
        let layout = RecordingWaveLayout(length: 174_000, across: view.width, height: view.height, closer: sheet.closer)
        sheet.laid(layout, cursor: cursor)
        scroll.contentSize = CGSize(width: view.width, height: layout.content)
    }

    func testTheMapLeadsTheWaveWhichThenFollowsTheSoundNoMoreUntilPlay() {
        let (sheet, scroll) = sheet()
        XCTAssertEqual(sheet.shown, 0..<20_000)
        XCTAssertTrue(sheet.follows)
        sheet.lead(to: 60_000)
        XCTAssertEqual(scroll.contentOffset.y, 6 * PolkaRecordMeasure.waveStep)
        XCTAssertEqual(sheet.shown, 60_000..<80_000)
        XCTAssertFalse(sheet.follows)
        sheet.goes(with: 5_000)
        XCTAssertEqual(scroll.contentOffset.y, 6 * PolkaRecordMeasure.waveStep, "the sound plays on without it")
        sheet.follow(65_000)
        XCTAssertTrue(sheet.follows)
        XCTAssertEqual(scroll.contentOffset.y, 6 * PolkaRecordMeasure.waveStep, "the row shows already")
        sheet.turn(later: true)
        XCTAssertEqual(sheet.shown, 80_000..<100_000)
        sheet.turn(later: false)
        XCTAssertEqual(sheet.shown, 60_000..<80_000)
        sheet.step(later: true)
        XCTAssertEqual(sheet.shown, 70_000..<90_000, "the keyboard's step is a row")
        sheet.step(later: false)
        XCTAssertEqual(sheet.shown, 60_000..<80_000)
        sheet.lead(to: 0)
        sheet.step(later: false)
        XCTAssertEqual(sheet.shown, 0..<20_000, "nothing before the start")
    }

    func testTheWaveDrawnCloserStaysWhereItWas() {
        let (sheet, scroll) = sheet()
        sheet.lead(to: 60_000)
        XCTAssertEqual(sheet.scale(closer: true), 5)
        lay(sheet, scroll, cursor: 0)
        XCTAssertEqual(sheet.shown?.lowerBound, 60_000, "from the same moment")
        XCTAssertEqual(sheet.scale(closer: false), 10)
        lay(sheet, scroll, cursor: 78_000)
        XCTAssertEqual(sheet.shown?.lowerBound, 60_000)
        _ = sheet.scale(closer: true)
        lay(sheet, scroll, cursor: 78_000)
        XCTAssertEqual(sheet.shown?.lowerBound, 75_000, "the cursor that showed is kept in view")
    }

    func testTheScrollViewLeavesTheTwoFingersToThePinch() {
        let (sheet, scroll) = sheet()
        sheet.pinch(by: 2, about: CGPoint(x: 600, y: 150))
        XCTAssertFalse(scroll.isScrollEnabled)
        XCTAssertEqual(sheet.closer, 2)
        sheet.pinch(by: 100, about: CGPoint(x: 600, y: 150))
        XCTAssertEqual(sheet.closer, 2.5, "no closer than its bars")
        sheet.endPinch()
        XCTAssertTrue(scroll.isScrollEnabled)
    }

    /// ZV-40: the bookmarks have their numbers on the map in the recording's order, the marks counted; the title's line.
    func testTheMapsSegmentsAndTheTitlesLine() {
        func entry(_ id: String, _ name: String?, _ start: Int, _ end: Int?) -> RecordingWorkAnswer.Segment {
            RecordingWorkAnswer.Segment(id: id, name: name, startMs: start, endMs: end, createdAt: "")
        }
        let saved = [entry("1", nil, 1_000, 3_000), entry("2", "A", 4_000, nil), entry("3", "B", 5_000, 6_000)]
        XCTAssertEqual(PolkaRecordingMap.sections(saved), [PolkaMapPicture.Section(number: 1, name: "", span: 1_000..<3_000),
                                                           PolkaMapPicture.Section(number: 3, name: "B", span: 5_000..<6_000)])
        XCTAssertEqual(PolkaRecordingHeader.line(length: 174_000, composer: "Бетховен"), "2:54 · Бетховен")
        XCTAssertEqual(PolkaRecordingHeader.line(length: 0, composer: ""), "")
    }
}
