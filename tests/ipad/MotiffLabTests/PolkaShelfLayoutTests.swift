import XCTest

@testable import MotiffLab

/// Where the shelf's groups stand (kit rules, «Полка „Место в центре“»; Andrei's assignment of 29.12; canvas NT-02, NE-09, NE-27, NE-32, NE-33,
/// P-01, PS-09, PS-16, PD-09, PD-10) on every iPad and in every window: the numbers of the boards, a point or so apart; the notes, a
/// PDF and a recording have them in the same places; no target is smaller, nothing overlaps or leaves the shelf.
final class PolkaShelfLayoutTests: XCTestCase {
    private typealias Group = PolkaShelfLayout.Group
    private let reach = PolkaSize.reach
    /// Every iPad's width in both orientations, and the parts of the screen its windows take.
    private let widths: [CGFloat] = [320, 375, 438, 507, 590, 639, 744, 768, 810, 820, 834, 1_024, 1_032, 1_080, 1_112, 1_133, 1_180, 1_194, 1_210, 1_366, 1_376]

    /// The middle: the arrows with the place between them, 384, and as narrow as the arrows let it be with the place whole, 348.
    private let middle = 2 * PolkaShelfMeasure.arrow + 2 * PolkaSpace.xs + PolkaSize.shelfPlace
    private let leastMiddle = 2 * PolkaShelfMeasure.arrowLeast + 2 * PolkaSpace.xxs + PolkaSize.shelfPlace

    /// The two groups that are measured, as every shelf has them.
    private func sizes(grown: CGFloat = 0, height: CGFloat = PolkaSize.reach) -> PolkaShelfLayout.Sizes {
        let whole = middle + grown
        let least = 2 * PolkaShelfMeasure.arrowLeast + 2 * PolkaSpace.xxs + PolkaPlaceBlock.leastWidth
        let speed = 2 * PolkaSize.shelfTempoStep + PolkaSize.shelfTempo
        return .init(middle: { room in CGSize(width: min(whole, max(room ?? whole, least)), height: height) },
                     speed: { [reach] room in CGSize(width: (room ?? .infinity) < speed ? PolkaSize.shelfTempo : speed, height: reach) })
    }

    private func plan(_ width: CGFloat, alone: Bool = false, hasBack: Bool = false) -> PolkaShelfLayout.Plan {
        PolkaShelfLayout.plan(width: width, sizes: sizes(), alone: alone, hasBack: hasBack)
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
        stands(plan, .left, 12, 290, "NT-02")
        stands(plan, .metronome, 296, 404, "NT-02")
        stands(plan, .middle, 405, 789, "NT-02")
        XCTAssertEqual(plan[.speed].minX, 806, accuracy: 1, "NT-02")
        stands(plan, .edge, 1_022, 1_182, "NT-02")
    }

    /// A draft's sheet (B-11, DR-04): «Сравнить» 96 wide between the place and the speed, two buttons at the edge; one row where the notes have one, the
    /// place whole, and nothing over anything else in any window.
    func testADraftsSheetHasRoomForComparing() {
        func plan(_ width: CGFloat) -> PolkaShelfLayout.Plan { PolkaShelfLayout.plan(width: width, sizes: sizes(), hasBack: true, draft: true) }
        for width in widths {
            let plan = plan(width), frames = Group.allCases.map { plan[$0] }
            XCTAssertEqual(rows(plan) == 1, width >= PolkaSize.shelfOneRow, "\(width)")
            XCTAssertEqual(plan[.back].width, PolkaShelfMeasure.compare, "\(width)")
            if width >= 590 { XCTAssertGreaterThanOrEqual(plan[.middle].width, leastMiddle - 1, "\(width)") }
            for (index, one) in frames.enumerated() {
                XCTAssertGreaterThanOrEqual(one.minX, 0, "\(width), \(Group.allCases[index])")
                XCTAssertLessThanOrEqual(one.maxX, width, "\(width), \(Group.allCases[index])")
                for other in frames.dropFirst(index + 1) { XCTAssertFalse(one.insetBy(dx: 0.5, dy: 0.5).intersects(other), "\(width), \(Group.allCases[index])") }
            }
        }
        let board = plan(1_194)
        XCTAssertEqual(board[.middle].midX, 597, accuracy: 12, "DR-04: the pair in the middle")
        stands(board, .speed, 870, 1_074, "DR-04", by: 6)
        XCTAssertEqual(board[.edge].maxX, 1_182)
    }

    /// With the way back only the arrows by the place give it room, and nothing but the place moves (NE-27).
    func testTheWayBackTakesItsRoomFromTheArrowsByThePlace() {
        let (usual, back) = (plan(1_194), plan(1_194, hasBack: true))
        stands(back, .middle, 406, 754, "NE-27")
        stands(back, .back, 755, 804, "NE-27")
        for group in [Group.left, .metronome, .speed, .edge] { XCTAssertEqual(back[group], usual[group], "\(group)") }
        for width in [1_133, 834, 744, 590, 375] as [CGFloat] { XCTAssertEqual(plan(width, hasBack: true), plan(width), "\(width)") }
    }

    func testUprightOnAMiniInLandscapeAndInHalfTheScreenItStandsAsOnTheBoards() {
        for (width, board, middle) in [(834, "P-01", 225), (1_133, "NE-32", 374.5), (1_080, "NE-33", 348)] as [(CGFloat, String, CGFloat)] {
            let plan = plan(width)
            XCTAssertEqual(plan.size.height, PolkaSize.shelfPortrait, board)
            stands(plan, .middle, middle, middle + 384, board)
            stands(plan, .back, middle + 388, middle + 437, board)
            stands(plan, .edge, width - 164, width - 4, board)
            stands(plan, .left, 24, 302, board)
            stands(plan, .metronome, 308, 416, board, by: 2)
            XCTAssertEqual(plan[.speed].maxX, width - 24, accuracy: 1, board)
        }
        let half = plan(590)
        XCTAssertEqual(half.size.height, PolkaSize.shelfPortrait)
        stands(half, .back, 4, 53, "NE-09")
        stands(half, .middle, 53, 426, "NE-09")
        stands(half, .edge, 426, 586, "NE-09")
        stands(half, .left, 4, 278, "NE-09")
        stands(half, .metronome, 282, 378, "NE-09", by: 2)
        XCTAssertEqual(half[.speed].maxX, 586, accuracy: 1, "NE-09")
    }

    /// Andrei, 26.12: one row fits from `size.shelf-one-row` on, 1172, narrower it is two (NE-32, NE-33); a third of the screen has three.
    func testHowManyRowsAWidthHas() {
        for width in [PolkaSize.shelfOneRow, 1_180, 1_194, 1_210, 1_366, 1_376] as [CGFloat] {
            XCTAssertEqual(rows(plan(width)), 1, "\(width)")
            XCTAssertEqual(plan(width)[.middle].midX, width / 2, accuracy: 1, "\(width)")
        }
        for width in [PolkaSize.shelfOneRow - 1, 1_133, 1_080, 1_024, 834, 820, 810, 768, 744, 639, 590] as [CGFloat] { XCTAssertEqual(rows(plan(width)), 2, "\(width)") }
        for width in [560, 507, 438, 375] as [CGFloat] {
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

    /// Upright on a mini the middle gives way to the way back, whether there is one or not.
    func testWhereTheWayBackHasNoRoomTheMiddleGivesWay() {
        for (width, shift) in [(744, 41), (820, 3), (834, 0), (1_024, 0)] as [(CGFloat, CGFloat)] {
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
        stands(third, .middle, 4, 371, "PD-10")
        XCTAssertGreaterThan(third[.metronome].minY, third[.middle].maxY)
        XCTAssertEqual(third[.metronome].midY, third[.speed].midY)
        XCTAssertEqual(third[.speed].width, sizes().speed(nil).width, "no target is smaller")
        XCTAssertEqual(third[.edge].width, PolkaShelfMeasure.edgeWidth)
    }

    /// At every width of a window, also with the words of the place grown by the text size: each group is there, no target is under
    /// 44 wide or 64 high, and the sound, the repeat and the hands with the metronome keep their widths.
    func testNoTargetIsSmallerNothingOverlapsAndNothingLeavesTheShelf() {
        for width in widths + Array(stride(from: CGFloat(320), through: 1_400, by: 7)) {
            for (alone, plan) in [(false, plan(width)), (false, plan(width, hasBack: true)), (true, plan(width, alone: true)),
                                  (false, PolkaShelfLayout.plan(width: width, sizes: sizes(grown: 60, height: 96)))] {
                let shown = Group.allCases.map { plan[$0] }.filter { $0.width > 0 }
                let missing = Group.allCases.filter { plan[$0].width == 0 }
                if !alone { XCTAssertTrue(missing.isEmpty || missing == [.back] && rows(plan) == 1, "\(missing) at \(width)") }
                for (index, frame) in shown.enumerated() {
                    XCTAssertGreaterThanOrEqual(frame.height, reach, "\(width)")
                    XCTAssertTrue(CGRect(origin: .zero, size: plan.size).insetBy(dx: -0.01, dy: 0).contains(frame), "\(frame) on the shelf at \(width)")
                    for other in shown.dropFirst(index + 1) {
                        XCTAssertTrue(frame.insetBy(dx: 0.01, dy: 0).intersection(other).isEmpty, "\(frame) and \(other) at \(width)")
                    }
                }
                XCTAssertGreaterThanOrEqual(plan[.metronome].width, PolkaShelfMeasure.metronomeNarrow, "\(width)")
                XCTAssertGreaterThanOrEqual(plan[.middle].width, min(width - 2 * PolkaShelfLayout.gap, alone ? leastMiddle - PolkaSize.shelfPlace + PolkaPlaceBlock.leastWidth : leastMiddle), "the place whole at \(width)")
            }
        }
    }
}
