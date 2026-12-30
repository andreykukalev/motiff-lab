import XCTest

@testable import MotiffLab

/// The windows a recording's notes are heard in and how they become one list (1.34, #1453).
final class HearingWindowsTests: XCTestCase {
    private func span(_ key: Int, _ start: Int, _ end: Int, begins: Bool = true, ends: Bool = true) -> HeardSpan {
        HeardSpan(note: HeardNote(key: key, start: start, end: end, velocity: 64), begins: begins, ends: ends)
    }

    private func list(_ heard: [Int: [HeardSpan]]) -> [[Int]] {
        HearingWindows.joined(heard).map { [$0.key, $0.start, $0.end] }
    }

    func testEveryMomentIsHeardWithItsSurroundings() {
        XCTAssertEqual(HearingWindows(milliseconds: 0).count, 0)
        XCTAssertEqual(HearingWindows(milliseconds: 13_000).count, 1)
        XCTAssertEqual(HearingWindows(milliseconds: 13_001).count, 2)
        XCTAssertEqual(HearingWindows.sound(of: 0), -2_000..<14_000)
        XCTAssertEqual(HearingWindows.sound(of: 2), 24_000..<40_000)
    }

    func testTheWindowsUnderAStretch() {
        let plan = HearingWindows(milliseconds: 60_000)
        XCTAssertEqual(plan.windows(under: 0..<13_000), 0..<1, "a stretch that ends at a seam needs only what is before it")
        XCTAssertEqual(plan.windows(under: 12_999..<13_001), 0..<2)
        XCTAssertEqual(plan.windows(under: 26_000..<26_000), 2..<3, "an empty stretch is its moment")
        XCTAssertEqual(plan.windows(under: -500..<90_000), 0..<5, "what lies outside the recording needs nothing")
        XCTAssertEqual(plan.windows(under: 90_000..<95_000), 4..<5)
        XCTAssertEqual(HearingWindows(milliseconds: 0).windows(under: 0..<1_000), 0..<0)
    }

    /// What the musician looks at comes first, then what follows it, then what is before it, the nearest first.
    func testWhatIsInViewIsHeardFirst() {
        let plan = HearingWindows(milliseconds: 60_000)
        var heard: Set<Int> = []
        var order: [Int] = []
        while let next = plan.next(after: heard, lookingAt: 27_000..<30_000) {
            order.append(next)
            heard.insert(next)
        }
        XCTAssertEqual(order, [2, 3, 4, 1, 0])
        XCTAssertNil(HearingWindows(milliseconds: 0).next(after: [], lookingAt: 0..<0))
    }

    /// Both windows hear a note struck near their seam, a few milliseconds apart: it is one note.
    func testANoteAtASeamIsOneNote() {
        XCTAssertEqual(list([0: [span(60, 12_990, 13_400)], 1: [span(60, 13_004, 13_410)]]), [[60, 12_990, 13_400]])
        XCTAssertEqual(list([0: [span(60, 13_010, 13_400)], 1: [span(60, 12_996, 13_400)]]), [[60, 13_010, 13_400]])
        XCTAssertEqual(list([0: [], 1: [span(60, 12_970, 13_400)]]), [[60, 12_970, 13_400]], "heard by the later window alone")
    }

    /// A window's second before the seam and after its own step belongs to its neighbours.
    func testANoteBelongsToTheWindowItWasStruckIn() {
        XCTAssertEqual(list([0: [span(60, 5_000, 5_300)], 1: [span(62, 12_000, 12_200), span(64, 14_000, 14_500)]]), [[60, 5_000, 5_300], [64, 14_000, 14_500]])
    }

    /// The window in view is heard first, and the one before it last: what it heard before its step is not left out meanwhile.
    func testANoteBeforeAWindowHeardAloneIsNotLost() {
        let later = [1: [span(40, 12_800, 15_000)]]
        XCTAssertEqual(list(later), [[40, 12_800, 15_000]])
        XCTAssertEqual(list(later.merging([0: [span(40, 12_790, 14_000, ends: false)]]) { one, _ in one }), [[40, 12_790, 15_000]], "and once when both heard it")
    }

    func testALongNoteGoesOnThroughTheWindows() {
        let cut = [
            0: [span(40, 10_000, 14_000, ends: false)],
            1: [span(40, 11_000, 27_000, begins: false, ends: false)],
            2: [span(40, 24_000, 30_500, begins: false)],
        ]
        XCTAssertEqual(list(cut), [[40, 10_000, 30_500]])
        XCTAssertEqual(list(cut.filter { $0.key == 0 }), [[40, 10_000, 14_000]], "with the next window not heard it ends where it was cut")
        XCTAssertEqual(list(cut.filter { $0.key != 1 }), [[40, 10_000, 14_000]], "nor is a window left out jumped over")
        XCTAssertEqual(list(cut.filter { $0.key == 2 }), [], "where it was struck is not known")
    }

    /// The next window hears the key struck again: the first note ends there, whatever the window before made of it.
    func testAKeyStruckAgainEndsTheNoteBefore() {
        let heard = [0: [span(40, 10_000, 14_000, ends: false)], 1: [span(40, 11_000, 13_300, begins: false), span(40, 13_300, 15_000)]]
        XCTAssertEqual(list(heard), [[40, 10_000, 13_300], [40, 13_300, 15_000]])
        XCTAssertEqual(list([0: [span(40, 10_000, 14_000)], 1: [span(40, 13_500, 15_000)]]), [[40, 10_000, 13_500], [40, 13_500, 15_000]])
    }

    func testTheListIsInTimeOrderThenByKey() {
        XCTAssertEqual(list([0: [span(64, 100, 200), span(60, 100, 300), span(72, 50, 90)]]), [[72, 50, 90], [60, 100, 300], [64, 100, 200]])
    }
}
