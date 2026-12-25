import XCTest

@testable import MotiffLab

/// Where the shelf's groups stand (kit rules, «Полка „Место в центре“», 23.12; Andrei's design and answers of 23.12;
/// canvas PS-01…PS-08, P-01, R-01…R-07) on every iPad and in every window: the place's middle is the screen's in one row,
/// nothing moves with what is chosen or sounds, no target is smaller, nothing overlaps or leaves the shelf.
final class PolkaShelfLayoutTests: XCTestCase {
    private typealias Group = PolkaShelfLayout.Group
    private let reach = PolkaSize.reach

    /// The middle: the arrows with the place between them, the usual one or with a long name.
    private func middle(long: Bool) -> CGFloat {
        2 * PolkaSize.shelfStep + 2 * PolkaSpace.xs + (long ? PolkaSize.shelfPlaceLong : PolkaSize.shelfPlace)
    }

    /// The groups as the notes' shelf (PolkaPieceShelf) and a recording's (PolkaRecordingShelf) measure them.
    private func sizes(recording: Bool = false, long: Bool = false, height: CGFloat = PolkaSize.reach) -> PolkaShelfLayout.Sizes {
        let gap = PolkaMeasure.shelfGap
        let whole = middle(long: long)
        let usual = middle(long: false)
        let hands = 3 * PolkaSize.shelfHand
        let metronome = recording ? 0 : reach
        let tempo = 2 * PolkaSize.shelfTempoStep + PolkaSize.shelfTempo
        return .init(left: CGSize(width: recording ? 4 * reach + 3 * gap : 2 * reach + 2 * gap + hands, height: reach),
                     slot: recording ? .zero : CGSize(width: reach, height: reach),
                     middle: { [reach] room in CGSize(width: min(whole, max(room ?? whole, reach)), height: height) },
                     longer: whole - usual,
                     right: { [reach] room in
                         let compact = (room ?? .infinity) < metronome + tempo
                         return CGSize(width: metronome + (compact ? PolkaSize.shelfTempo : tempo), height: reach)
                     },
                     edge: CGSize(width: recording ? 3 * PolkaMeasure.shelfEdgeNarrow : 2 * PolkaMeasure.shelfEdgeWidth, height: reach))
    }

    private func notes(_ width: CGFloat, long: Bool = false) -> PolkaShelfLayout.Plan {
        PolkaShelfLayout.plan(width: width, sizes: sizes(long: long))
    }

    private func recording(_ width: CGFloat) -> PolkaShelfLayout.Plan {
        PolkaShelfLayout.plan(width: width, sizes: sizes(recording: true), hole: reach)
    }

    /// The rows by the middles of the groups in them.
    private func rows(_ plan: PolkaShelfLayout.Plan) -> Int {
        Set(plan.frames.values.filter { $0.width > 0 }.map { $0.midY.rounded() }).count
    }

    /// PS-01 on the 11-inch iPad: the numbers of the canvas, at most a point apart.
    func testTheShelfOfThe11InchIPadStandsAsOnTheCanvas() {
        let plan = notes(1_194)
        XCTAssertEqual(plan.size, CGSize(width: 1_194, height: PolkaSize.shelf))
        XCTAssertEqual(plan[.left].minX, 20)
        XCTAssertEqual(plan[.left].maxX, 298)
        XCTAssertEqual(plan[.slot].minX, 352, accuracy: 1)
        XCTAssertEqual(plan[.middle].minX, 421)
        XCTAssertEqual(plan[.middle].maxX, 773)
        XCTAssertEqual(plan[.right].minX, 787)
        XCTAssertEqual(plan[.edge].minX, 1_078)
        XCTAssertEqual(plan[.edge].maxX, 1_182)
    }

    func testInLandscapeThePlaceStandsInTheMiddleOfOneRow() {
        for width in [1_376, 1_366, 1_210, 1_194, 1_180, 1_133, 1_112] as [CGFloat] {
            for long in [false, true] {
                let plan = notes(width, long: long)
                XCTAssertEqual(rows(plan), 1, "\(width)")
                XCTAssertEqual(plan.size.height, PolkaSize.shelf, "\(width)")
                XCTAssertEqual(plan[.middle].midX, width / 2, accuracy: 1, "\(width)")
            }
        }
    }

    /// Issue #1293: two signs take the room free at the slot's left, on every iPad with one row or two, and nothing else moves.
    func testTheSignsLeftOfTheArrowTakeOnlyFreeRoom() {
        for (width, room) in [(1_366, 128), (1_194, 115), (1_133, 84), (834, 128), (744, 128)] as [(CGFloat, CGFloat)] {
            var wide = sizes()
            wide.slotMost = 2 * reach
            let plan = PolkaShelfLayout.plan(width: width, sizes: wide)
            XCTAssertEqual(plan[.slot].width, room, accuracy: 1, "\(width)")
            XCTAssertEqual(plan[.slot].maxX, notes(width)[.slot].maxX, "\(width)")
            for group in [PolkaShelfLayout.Group.left, .middle, .right, .edge] {
                XCTAssertEqual(plan[group], notes(width)[group], "\(width) \(group)")
                XCTAssertFalse(plan[group].intersects(plan[.slot]), "\(width) \(group)")
            }
        }
    }

    /// 152 high: portrait, half the screen, and in landscape the 10.2- and the 9.7-inch iPad (Andrei, 23.12: «две строки,
    /// кнопки не меньше»); over the place and the side, under them the sound and the tempo.
    func testInPortraitInHalfTheScreenAndOnTheSmallerIPadsItIsTwoRows() {
        for width in [1_080, 1_024, 1_032, 834, 820, 810, 768, 744, 683, 590, 585] as [CGFloat] {
            let plan = notes(width)
            XCTAssertEqual(rows(plan), 2, "\(width)")
            XCTAssertEqual(plan.size.height, PolkaSize.shelfPortrait, "\(width)")
            XCTAssertEqual(plan[.middle].midY, plan[.edge].midY, "\(width)")
            XCTAssertEqual(plan[.left].midY, plan[.right].midY, "\(width)")
            XCTAssertGreaterThan(plan[.left].minY, plan[.middle].maxY, "\(width)")
            XCTAssertEqual(plan[.right].width, sizes().right(nil).width, "«−» and «+» stay, \(width)")
        }
        XCTAssertEqual(notes(834)[.middle].midX, 417, accuracy: 1, "P-01")
        XCTAssertEqual(notes(834)[.left].minX, PolkaSpace.xxl, "P-01")
    }

    /// The page of the larger notes takes the shelf as high as it stands on each iPad, either way round (#1332).
    func testTheLargerNotesPageLeavesTheShelfItsHeight() {
        for width in [1_376, 1_366, 1_210, 1_194, 1_180, 1_133, 1_112, 1_080, 1_024, 1_032, 834, 820, 810, 768, 744] as [CGFloat] {
            XCTAssertEqual(PolkaPieceShelf.height(width: width), notes(width).size.height, "\(width)")
        }
    }

    /// A third of the screen (Andrei, 23.12): the place with its arrows; the sound, the repeat and the hands; the tempo
    /// and the side. In the narrowest window the number stands alone, its «−» and «+» in the speed's window.
    func testInAThirdOfTheScreenItIsThreeRows() {
        for width in [507, 438, 375] as [CGFloat] {
            let plan = notes(width)
            XCTAssertEqual(rows(plan), 3, "\(width)")
            XCTAssertLessThan(plan[.middle].midY, plan[.left].midY, "\(width)")
            XCTAssertLessThan(plan[.left].midY, plan[.right].midY, "\(width)")
            XCTAssertEqual(plan[.right].midY, plan[.edge].midY, "\(width)")
            XCTAssertEqual(plan[.right].width, sizes().right(nil).width, "\(width)")
        }
        let narrowest = notes(320)
        XCTAssertEqual(rows(narrowest), 3)
        XCTAssertEqual(narrowest[.right].width, reach + PolkaSize.shelfTempo, "the metronome and the number alone")
    }

    /// Andrei, 23.12: one width for the whole piece, 232 where any of its phrases has a long name, on a mini and in a
    /// narrow window always 204.
    func testALongNameMakesTheMiddleWiderButNotOnAMiniOrInANarrowWindow() {
        for width in [1_366, 1_210, 1_194, 1_180, 1_080, 1_024, 834, 820, 768] as [CGFloat] {
            XCTAssertEqual(notes(width, long: true)[.middle].width, middle(long: true), "\(width)")
        }
        for width in [1_133, 744, 683, 590, 375] as [CGFloat] {
            XCTAssertEqual(notes(width, long: true)[.middle].width, middle(long: false), "\(width)")
            XCTAssertEqual(notes(width, long: true), notes(width), "nothing else moves, \(width)")
        }
        XCTAssertFalse(PolkaPlaceBlock.hasLongName(["Фраза 12", "Часть 12б", "тема"]))
        XCTAssertTrue(PolkaPlaceBlock.hasLongName(["тема", "тема снова"]), "ten characters")
        XCTAssertFalse(PolkaPlaceBlock.hasLongName([]))
    }

    /// Issue #1220: a recording has the same shelf; where the notes have the metronome its place stays empty, so the tempo
    /// is where it is on the notes, and only a mini gives that place up.
    func testARecordingsShelfStandsAsTheNotesAndKeepsTheMetronomesPlace() {
        for width in [1_366, 1_210, 1_194, 1_180] as [CGFloat] {
            let (notes, recording) = (notes(width), recording(width))
            XCTAssertEqual(recording[.middle], notes[.middle], "\(width)")
            XCTAssertEqual(recording[.left].minX, notes[.left].minX, "\(width)")
        }
        for width in [1_366, 1_210, 1_194] as [CGFloat] {
            XCTAssertEqual(recording(width)[.right].maxX, notes(width)[.right].maxX, accuracy: 1, "the tempo, \(width)")
        }
        XCTAssertEqual(recording(1_180)[.right].maxX, notes(1_180)[.right].maxX, accuracy: PolkaSpace.sm, "six points short of the room")
        let mini = recording(1_133)
        XCTAssertEqual(rows(mini), 1)
        XCTAssertEqual(mini[.right].minX, mini[.middle].maxX + PolkaMeasure.shelfBeside, accuracy: 1, "nearer the middle")
        for width in [1_024, 834, 744, 590] as [CGFloat] { XCTAssertEqual(rows(recording(width)), 2, "\(width)") }
        XCTAssertEqual(rows(recording(375)), 3)
    }

    /// PS-09 and PS-16: a PDF's shelf, the pages between their arrows and the metronome with the tempo alone, is one row of
    /// 88 in both orientations, on a mini too; upright the middle gives the tempo its room (E-pdf-10).
    func testAPdfsShelfIsOneRowUprightToo() {
        let nothing = CGSize.zero
        let whole = sizes()
        let pdf = PolkaShelfLayout.Sizes(left: nothing, middle: whole.middle, right: whole.right, edge: nothing)
        let wide = PolkaShelfLayout.plan(width: 1_194, sizes: pdf)
        XCTAssertEqual(wide[.middle].minX, 421, "PS-09")
        XCTAssertEqual(wide[.right].minX, 787, "PS-09")
        for width in [1_194, 1_024, 834, 820, 744] as [CGFloat] {
            let plan = PolkaShelfLayout.plan(width: width, sizes: pdf)
            XCTAssertEqual(plan.size.height, PolkaSize.shelf, "\(width)")
            XCTAssertGreaterThanOrEqual(plan[.right].minX, plan[.middle].maxX + PolkaShelfLayout.gap, "\(width)")
            XCTAssertLessThanOrEqual(plan[.right].maxX, width, "\(width)")
            XCTAssertGreaterThanOrEqual(plan[.middle].minX, 0, "\(width)")
        }
        let upright = PolkaShelfLayout.plan(width: 834, sizes: pdf)
        XCTAssertEqual(upright[.right].maxX, 834 - PolkaSpace.sm, "PS-16")
        XCTAssertEqual(upright[.middle].midX, 834 / 2, accuracy: PolkaSpace.xxl, "as near the middle as the tempo leaves it")
    }

    /// PD-09 and PD-10: in half the screen a PDF's shelf is one row still, its middle narrower; in a third two rows, the
    /// tempo under the pages.
    func testAPdfsShelfInHalfAndInAThirdOfTheScreen() {
        let whole = sizes(), narrow = middle(long: false) - PolkaSize.shelfPlace + PolkaMeasure.shelfPagesNarrow
        let pdf = PolkaShelfLayout.Sizes(left: .zero, middle: { CGSize(width: max(whole.middle($0).width, narrow), height: PolkaSize.reach) },
                                         right: whole.right, edge: .zero)
        let half = PolkaShelfLayout.plan(width: 590, sizes: pdf)
        XCTAssertEqual(half.size.height, PolkaSize.shelf)
        XCTAssertEqual(half[.middle].width, narrow)
        XCTAssertEqual(590 / 2 - half[.middle].midX, 121, accuracy: 1, "the kit's «сдвиг 121»")
        XCTAssertEqual(half[.right].width, whole.right(nil).width, "no target is smaller")
        XCTAssertEqual(744 / 2 - PolkaShelfLayout.plan(width: 744, sizes: pdf)[.middle].midX, 66, accuracy: 1, "a mini upright")
        let third = PolkaShelfLayout.plan(width: 375, sizes: pdf)
        XCTAssertEqual(third.size.height, PolkaSize.shelfPortrait)
        XCTAssertEqual(third[.middle].width, middle(long: false))
        XCTAssertEqual(third[.middle].midX, 375 / 2, accuracy: 1)
        XCTAssertEqual(third[.right].midX, 375 / 2, accuracy: 1)
        XCTAssertGreaterThan(third[.right].minY, third[.middle].maxY)
    }

    /// At every width of a window, also with the words of the place grown by the text size.
    func testNoTargetIsSmallerNothingOverlapsAndNothingLeavesTheShelf() {
        for width in stride(from: CGFloat(320), through: 1_400, by: 7) {
            for plan in [notes(width), notes(width, long: true), recording(width),
                         PolkaShelfLayout.plan(width: width, sizes: sizes(long: true, height: 96))] {
                let shown = Group.allCases.map { plan[$0] }.filter { $0.width > 0 }
                for (index, frame) in shown.enumerated() {
                    XCTAssertGreaterThanOrEqual(frame.height, reach, "\(width)")
                    XCTAssertTrue(CGRect(origin: .zero, size: plan.size).contains(frame), "\(frame) on the shelf at \(width)")
                    for other in shown.dropFirst(index + 1) {
                        XCTAssertTrue(frame.intersection(other).isEmpty, "\(frame) and \(other) at \(width)")
                    }
                }
                XCTAssertGreaterThanOrEqual(plan[.middle].width, min(width - 2 * PolkaShelfLayout.gap, middle(long: false)), "\(width)")
            }
        }
    }
}
