import XCTest

@testable import MotiffLab

/// Where the shelf's groups stand (kit rules, «Полка „Место в центре“»; Andrei's assignment of 26.12; canvas NE-06, NE-09, NE-32, NE-33,
/// P-01, PS-09, PS-16, PD-09, PD-10) on every iPad and in every window: the numbers of the boards, a point or so apart; the notes, a
/// PDF and a recording have them in the same places; no target is smaller, nothing overlaps or leaves the shelf.
final class PolkaShelfLayoutTests: XCTestCase {
    private typealias Group = PolkaShelfLayout.Group
    private let reach = PolkaSize.reach
    /// Every iPad's width in both orientations, and the parts of the screen its windows take.
    private let widths: [CGFloat] = [320, 375, 438, 507, 590, 639, 744, 768, 810, 820, 834, 1_024, 1_032, 1_080, 1_112, 1_133, 1_180, 1_194, 1_210, 1_366, 1_376]

    /// The middle: the arrows with the place between them, the usual one or with a long name.
    private func middle(long: Bool) -> CGFloat {
        2 * PolkaSize.shelfStep + 2 * PolkaSpace.xs + (long ? PolkaSize.shelfPlaceLong : PolkaSize.shelfPlace)
    }

    /// The two groups that are measured, as every shelf has them.
    private func sizes(long: Bool = false, height: CGFloat = PolkaSize.reach) -> PolkaShelfLayout.Sizes {
        let whole = middle(long: long)
        let least = 2 * PolkaSize.shelfStep + 2 * PolkaSpace.xs + PolkaPlaceBlock.leastWidth
        let speed = 2 * PolkaSize.shelfTempoStep + PolkaSize.shelfTempo
        return .init(middle: { room in CGSize(width: min(whole, max(room ?? whole, least)), height: height) },
                     longer: whole - middle(long: false),
                     speed: { [reach] room in CGSize(width: (room ?? .infinity) < speed ? PolkaSize.shelfTempo : speed, height: reach) })
    }

    private func plan(_ width: CGFloat, long: Bool = false, alone: Bool = false) -> PolkaShelfLayout.Plan {
        PolkaShelfLayout.plan(width: width, sizes: sizes(long: long), alone: alone)
    }

    /// The rows by the middles of the groups in them.
    private func rows(_ plan: PolkaShelfLayout.Plan) -> Int {
        Set(plan.frames.values.filter { $0.width > 0 }.map { $0.midY.rounded() }).count
    }

    /// `group` stands from `from` to `to` as the board has it.
    private func stands(_ plan: PolkaShelfLayout.Plan, _ group: PolkaShelfLayout.Group, _ from: CGFloat, _ to: CGFloat, _ board: String,
                        by accuracy: CGFloat = 1, line: UInt = #line) {
        XCTAssertEqual(plan[group].minX, from, accuracy: accuracy, "\(board), \(group)", line: line)
        XCTAssertEqual(plan[group].maxX, to, accuracy: accuracy, "\(board), \(group)", line: line)
    }

    func testOnThe11InchIPadItStandsAsOnTheBoards() {
        let plan = plan(1_194)
        XCTAssertEqual(plan.size, CGSize(width: 1_194, height: PolkaSize.shelf))
        stands(plan, .left, 12, 290, "NE-06")
        stands(plan, .metronome, 296, 404, "NE-06", by: 2)
        stands(plan, .middle, 421, 773, "NE-06")
        stands(plan, .back, 777, 847, "NE-06")
        stands(plan, .speed, 852, 1_020, "NE-06", by: 2)
        stands(plan, .edge, 1_022, 1_182, "NE-06")
    }

    func testUprightOnAMiniInLandscapeAndInHalfTheScreenItStandsAsOnTheBoards() {
        for (width, board, middle) in [(834, "P-01", 241), (1_133, "NE-32", 391), (1_080, "NE-33", 364)] as [(CGFloat, String, CGFloat)] {
            let plan = plan(width)
            XCTAssertEqual(plan.size.height, PolkaSize.shelfPortrait, board)
            stands(plan, .middle, middle, middle + 352, board)
            stands(plan, .back, middle + 356, middle + 426, board)
            stands(plan, .edge, width - 164, width - 4, board)
            stands(plan, .left, 24, 302, board)
            stands(plan, .metronome, 308, 416, board, by: 2)
            stands(plan, .speed, width - 192, width - 24, board)
        }
        let half = plan(590)
        XCTAssertEqual(half.size.height, PolkaSize.shelfPortrait)
        stands(half, .back, 4, 74, "NE-09")
        stands(half, .middle, 74, 426, "NE-09")
        stands(half, .edge, 426, 586, "NE-09")
        stands(half, .left, 4, 278, "NE-09")
        stands(half, .metronome, 282, 378, "NE-09", by: 2)
        stands(half, .speed, 418, 586, "NE-09")
    }

    /// Andrei, 26.12: one row fits from `size.shelf-one-row` on, 1172, narrower it is two (NE-32, NE-33); a third of the screen has three.
    func testHowManyRowsAWidthHas() {
        for width in [PolkaSize.shelfOneRow, 1_180, 1_194, 1_210, 1_366, 1_376] as [CGFloat] {
            XCTAssertEqual(rows(plan(width)), 1, "\(width)")
            XCTAssertEqual(plan(width)[.middle].midX, width / 2, accuracy: 1, "\(width)")
        }
        for width in [PolkaSize.shelfOneRow - 1, 1_133, 1_080, 1_024, 834, 820, 810, 768, 744, 639, 590] as [CGFloat] { XCTAssertEqual(rows(plan(width)), 2, "\(width)") }
        for width in [589, 507, 438, 375] as [CGFloat] {
            let plan = plan(width)
            XCTAssertEqual(rows(plan), 3, "\(width)")
            XCTAssertLessThan(plan[.middle].midY, plan[.left].midY, "\(width)")
            XCTAssertEqual(plan[.left].midY, plan[.metronome].midY, "\(width)")
            XCTAssertLessThan(plan[.left].midY, plan[.speed].midY, "\(width)")
            XCTAssertEqual(plan[.back].midY, plan[.edge].midY, "\(width)")
        }
        XCTAssertEqual(plan(438)[.speed].width, sizes().speed(nil).width, "«−» and «+» stay")
        XCTAssertEqual(plan(375)[.speed].width, PolkaSize.shelfTempo, "the number alone, its «−» and «+» in the speed's window (Andrei, 23.12)")
    }

    /// Upright on a mini and on the 10.9-inch iPad the middle gives way to the way back, whether there is one or not.
    func testWhereTheWayBackHasNoRoomTheMiddleGivesWay() {
        for (width, shift) in [(744, 46), (820, 8), (834, 1), (1_024, 0)] as [(CGFloat, CGFloat)] {
            let plan = plan(width)
            XCTAssertEqual(width / 2 - plan[.middle].midX, shift, accuracy: 0.5, "\(width)")
            XCTAssertEqual(plan[.back].minX, plan[.middle].maxX + PolkaShelfLayout.gap, accuracy: 0.5, "\(width)")
        }
    }

    /// Issue #1413: what a view has not leaves its place empty, so the shelf of a PDF alone has the places of the notes', but upright, where
    /// it is one row (PS-16), and in a third of the screen, where its second row is the metronome, its tempo and «Инструменты» (PD-10).
    func testAPdfAloneHasThePlacesOfTheNotes() {
        for width in [1_376, 1_194, 1_180, 590] as [CGFloat] { XCTAssertEqual(plan(width, alone: true), plan(width), "\(width)") }

        let upright = plan(834, alone: true)
        XCTAssertEqual(upright.size.height, PolkaSize.shelf, "PS-16")
        XCTAssertLessThan(upright[.metronome].maxX, upright[.speed].minX)
        XCTAssertLessThan(upright[.speed].maxX, upright[.middle].minX)
        stands(upright, .edge, 724, 776, "PS-16")
        XCTAssertEqual(upright[.edge].midX, plan(834)[.edge].midX, "«Инструменты» where the notes have them")

        for width in [820, 768, 744] as [CGFloat] {
            let plan = plan(width, alone: true)
            XCTAssertEqual(rows(plan), 1, "\(width), one row on every iPad upright")
            XCTAssertEqual(plan[.edge].midX, self.plan(width)[.edge].midX, "\(width)")
        }

        let third = plan(375, alone: true)
        XCTAssertEqual(third.size.height, PolkaSize.shelfPortrait, "PD-10")
        stands(third, .middle, 12, 364, "PD-10")
        XCTAssertGreaterThan(third[.metronome].minY, third[.middle].maxY)
        XCTAssertEqual(third[.metronome].midY, third[.speed].midY)
        XCTAssertEqual(third[.speed].width, sizes().speed(nil).width, "no target is smaller")
        XCTAssertEqual(third[.edge].width, PolkaShelfMeasure.edgeWidth)
    }

    /// Andrei, 23.12: one width for the whole piece, 232 where any of its phrases has a long name and the shelf has the room; in a narrow
    /// window always 204.
    func testALongNameMakesTheMiddleWiderOnlyWhereThereIsTheRoom() {
        for width in [1_376, 1_366, 1_210, 1_133, 1_080, 1_024, 834, 820, 768] as [CGFloat] {
            XCTAssertEqual(plan(width, long: true)[.middle].width, middle(long: true), "\(width)")
        }
        for width in [1_194, 1_180, 744, 639, 590, 375] as [CGFloat] { XCTAssertEqual(plan(width, long: true), plan(width), "\(width)") }
        XCTAssertFalse(PolkaPlaceBlock.hasLongName(["Фраза 12", "Часть 12б", "тема"]))
        XCTAssertTrue(PolkaPlaceBlock.hasLongName(["тема", "тема снова"]), "ten characters")
        XCTAssertFalse(PolkaPlaceBlock.hasLongName([]))
    }

    /// At every width of a window, also with the words of the place grown by the text size: each group is there, no target is under
    /// 44 wide or 64 high, and the sound, the repeat and the hands with the metronome keep their widths.
    func testNoTargetIsSmallerNothingOverlapsAndNothingLeavesTheShelf() {
        for width in widths + Array(stride(from: CGFloat(320), through: 1_400, by: 7)) {
            for (alone, plan) in [(false, plan(width)), (false, plan(width, long: true)), (true, plan(width, alone: true)),
                                  (false, PolkaShelfLayout.plan(width: width, sizes: sizes(long: true, height: 96)))] {
                let shown = Group.allCases.map { plan[$0] }.filter { $0.width > 0 }
                if !alone { XCTAssertEqual(shown.count, Group.allCases.count, "none is missing at \(width)") }
                for (index, frame) in shown.enumerated() {
                    XCTAssertGreaterThanOrEqual(frame.height, reach, "\(width)")
                    XCTAssertTrue(CGRect(origin: .zero, size: plan.size).insetBy(dx: -0.01, dy: 0).contains(frame), "\(frame) on the shelf at \(width)")
                    for other in shown.dropFirst(index + 1) {
                        XCTAssertTrue(frame.insetBy(dx: 0.01, dy: 0).intersection(other).isEmpty, "\(frame) and \(other) at \(width)")
                    }
                }
                XCTAssertGreaterThanOrEqual(plan[.metronome].width, PolkaShelfMeasure.metronomeNarrow, "\(width)")
                XCTAssertGreaterThanOrEqual(plan[.middle].width, min(width - 2 * PolkaShelfLayout.gap, middle(long: false)), "\(width)")
            }
        }
    }
}
