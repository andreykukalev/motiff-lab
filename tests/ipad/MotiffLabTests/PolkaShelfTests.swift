import XCTest

@testable import MotiffLab

/// The light shelf of «Лист на пюпитре» (kit rules of 21.12; brief 6.8.4 item 13; Andrei's answers of 21.12): the
/// centre's set stands in the middle and is the same whatever the sides hold; short of room the sides go in a row over
/// it and its groups on to further rows, nothing leaves the shelf; the arrows go to the neighbouring own phrase (the
/// saved segment, on a recording); «Такт до места» and the hand show on the shelf only while they are on; the place's
/// handles show only while the place's panel is open; the recording's time mark is a «Закладка».
final class PolkaShelfTests: XCTestCase {
    /// The centre of the notes' shelf: the arrows with Play, «Повтор», the speed.
    private let centre = [CGSize(width: 228, height: 76), CGSize(width: 64, height: 64), CGSize(width: 216, height: 64)]
    private let block = CGSize(width: 232, height: 64)
    private let chips = CGSize(width: 100, height: 44)

    private func plan(_ width: CGFloat, leading: CGSize = .zero, trailing: CGSize = .zero, reserve: CGFloat = 180) -> PolkaShelfLayout.Plan {
        PolkaShelfLayout.plan(width: width, reserve: reserve, leading: leading, trailing: trailing, centre: centre, gap: 12)
    }

    func testTheCentreStandsInTheMiddleAndIsTheSameWhateverTheSidesHold() {
        let clean = plan(1_162)
        XCTAssertEqual(clean.size, CGSize(width: 1_162, height: PolkaSize.shelf), "one row")
        XCTAssertEqual(clean.frames[2], CGRect(x: 315, y: 6, width: 228, height: 76), "532 wide, in the middle of 1162")
        XCTAssertEqual(clean.frames[4].maxX, 1_162 - 315)
        for other in [plan(1_162, leading: block), plan(1_162, leading: block, trailing: chips), plan(1_162, trailing: chips)] {
            XCTAssertEqual(other.size, clean.size)
            XCTAssertEqual(Array(other.frames.dropFirst(2)), Array(clean.frames.dropFirst(2)), "nothing in the centre moves")
        }
        let placed = plan(1_162, leading: block, trailing: chips)
        XCTAssertEqual(placed.frames[0].minX, 0)
        XCTAssertEqual(placed.frames[1].maxX, 1_162, "the right group at the right edge")
    }

    func testALongPlaceGivesWayToTheCentre() {
        let long = plan(1_162, leading: CGSize(width: 400, height: 64))
        XCTAssertEqual(long.frames[0].width, 303, "the room beside the centre less the gap")
        XCTAssertEqual(long.frames[2].minX, 315)
    }

    func testShortOfRoomTheSidesStandOverTheCentreInEveryState() {
        let clean = plan(802)
        XCTAssertEqual(clean.size.height, PolkaSize.reach + PolkaSize.play, "two rows: the sides, then the centre")
        XCTAssertEqual(clean.frames[2], CGRect(x: 135, y: 64, width: 228, height: 76))
        let placed = plan(802, leading: block, trailing: chips)
        XCTAssertEqual(placed.size, clean.size, "the rows do not depend on what is chosen")
        XCTAssertEqual(Array(placed.frames.dropFirst(2)), Array(clean.frames.dropFirst(2)))
        XCTAssertEqual(placed.frames[0], CGRect(x: 0, y: 0, width: 232, height: 64))
        XCTAssertEqual(placed.frames[1], CGRect(x: 702, y: 0, width: 100, height: 64))
        XCTAssertEqual(plan(915).size.height, clean.size.height, "one row only where the centre fits between two sides")
        XCTAssertEqual(plan(916).size.height, PolkaSize.shelf)
    }

    func testInANarrowWindowTheCentresGroupsGoOnToFurtherRowsWhole() {
        let narrow = plan(343, leading: block, trailing: CGSize(width: 216, height: 64), reserve: 176)
        XCTAssertEqual(narrow.frames.count, 5, "every group is on the shelf: nothing goes into «Ещё»")
        XCTAssertEqual(narrow.frames[0].minY, 0)
        XCTAssertEqual(narrow.frames[1], CGRect(x: 127, y: 64, width: 216, height: 64), "the right group under the left one")
        XCTAssertEqual(narrow.frames[2], CGRect(x: 19.5, y: 128, width: 228, height: 76), "the arrows with Play and «Повтор» in a row")
        XCTAssertEqual(narrow.frames[3], CGRect(x: 259.5, y: 134, width: 64, height: 64))
        XCTAssertEqual(narrow.frames[4], CGRect(x: 63.5, y: 204, width: 216, height: 64), "the speed under them, whole")
        XCTAssertEqual(narrow.size, CGSize(width: 343, height: 268))
    }

    // MARK: - The arrows

    private let phrases: [Range<Double>] = [0..<1_920, 3_840..<5_760, 7_680..<9_600]

    func testAnArrowGoesToTheNeighbouringOwnPhraseOfThePlace() {
        func go(_ place: Range<Double>?, _ cursor: Double = 0, after: Bool) -> Range<Double>? {
            PolkaPieceSession.neighbour(of: place, cursor: cursor, phrases: phrases, parts: [], after: after)
        }
        XCTAssertEqual(go(phrases[1], after: true), phrases[2])
        XCTAssertEqual(go(phrases[1], after: false), phrases[0])
        XCTAssertNil(go(phrases[2], after: true), "the last one: said, nothing chosen")
        XCTAssertNil(go(phrases[0], after: false))
        XCTAssertEqual(go(2_000..<2_400, after: true), phrases[1], "from a place that is no phrase, by its start")
        XCTAssertEqual(go(4_000..<4_400, 9_000, after: false), phrases[1], "the place counts, not the cursor")
    }

    func testWithNoPlaceTheArrowCountsFromTheCursor() {
        func go(_ cursor: Double, after: Bool) -> Range<Double>? {
            PolkaPieceSession.neighbour(of: nil, cursor: cursor, phrases: phrases, parts: [], after: after)
        }
        XCTAssertEqual(go(0, after: true), phrases[1])
        XCTAssertEqual(go(4_000, after: true), phrases[2])
        XCTAssertEqual(go(4_000, after: false), phrases[1], "back to the start of the phrase the cursor is in")
        XCTAssertNil(go(0, after: false))
        XCTAssertNil(PolkaPieceSession.neighbour(of: nil, cursor: 0, phrases: [], parts: [], after: true), "no own phrases")
    }

    func testTheArrowsGoByPartsOnlyWhileAPartIsThePlace() {
        let parts: [Range<Double>] = [3_840..<4_800, 4_800..<5_760, 7_680..<8_640]
        func go(_ place: Range<Double>?, after: Bool) -> Range<Double>? {
            PolkaPieceSession.neighbour(of: place, cursor: 0, phrases: phrases, parts: parts, after: after)
        }
        XCTAssertEqual(go(parts[0], after: true), parts[1], "a part is the place: to the next part")
        XCTAssertEqual(go(parts[1], after: true), parts[2])
        XCTAssertEqual(go(parts[1], after: false), parts[0])
        XCTAssertEqual(go(phrases[1], after: true), phrases[2], "a whole phrase is the place: by whole phrases")
        XCTAssertEqual(go(nil, after: true), phrases[1], "no place: by whole phrases")
    }

    func testOnARecordingAnArrowGoesToTheNeighbouringSavedSegment() {
        let starts = [1_000, 4_000, 9_000]
        func go(_ segment: Int?, _ cursor: Int = 0, after: Bool) -> Int? {
            PolkaRecordingSession.neighbour(of: segment, cursor: cursor, starts: starts, after: after)
        }
        XCTAssertEqual(go(4_000, after: true), 2)
        XCTAssertEqual(go(4_000, after: false), 0)
        XCTAssertNil(go(9_000, after: true), "the last one")
        XCTAssertNil(go(1_000, after: false))
        XCTAssertEqual(go(nil, 5_000, after: true), 2, "no segment: from where the sound is")
        XCTAssertEqual(go(nil, 5_000, after: false), 1)
        XCTAssertEqual(go(2_000, 9_500, after: true), 1, "a segment not saved counts by its start, not the cursor")
        XCTAssertNil(PolkaRecordingSession.neighbour(of: nil, cursor: 0, starts: [], after: true))
    }

    // MARK: - What is on

    func testTheLeadBarAndTheHandShowOnTheShelfOnlyWhileTheyAreOn() {
        let beats = BarBeats(marks: (1...8).flatMap { bar in
            (1...3).map { beat in BarBeats.Mark(at: Double((bar - 1) * 1_440 + (beat - 1) * 480), place: BarBeat(bar: bar, beat: beat)) }
        })
        XCTAssertTrue(PolkaPieceShelf.leadBarShown(on: true, placeStart: 5, beats: beats))
        XCTAssertFalse(PolkaPieceShelf.leadBarShown(on: false, placeStart: 5, beats: beats), "off: only in the place's panel")
        XCTAssertFalse(PolkaPieceShelf.leadBarShown(on: true, placeStart: nil, beats: beats), "no place: a clean shelf")
        XCTAssertFalse(PolkaPieceShelf.leadBarShown(on: true, placeStart: 1, beats: beats), "no bar before the place: nothing sounds")

        XCTAssertEqual(PolkaPieceShelf.handShown(.left, apart: true), .left)
        XCTAssertEqual(PolkaPieceShelf.handShown(.right, apart: true), .right)
        XCTAssertNil(PolkaPieceShelf.handShown(.both, apart: true), "both hands: nothing to show")
        XCTAssertNil(PolkaPieceShelf.handShown(.left, apart: false), "the hands cannot be heard apart")
    }

    func testThePlacesHandlesShowOnlyWhileThePageIsToldSo() {
        var rules = InputRules(stylus: false, tool: .select)
        XCTAssertEqual(rules.page["placeHandles"] as? Bool, true, "as before, where no panel decides")
        rules.placeHandles = false
        XCTAssertEqual(rules.page["placeHandles"] as? Bool, false, "the place's panel is closed")
    }

    // MARK: - Words

    func testTheRecordingsTimeMarkIsABookmark() {
        let russian = UIText(language: "ru")
        let english = UIText(language: "en")
        XCTAssertEqual(russian["polkaRecording.mark"], "Закладка")
        XCTAssertEqual(english["polkaRecording.mark"], "Bookmark")
        for key in ["polkaRecording.mark.spoken", "polkaRecording.saved.name.mark", "polkaRecording.saved.rename.mark",
                    "polkaRecording.saved.told.marked", "polkaRecording.saved.told.removed.mark", "polkaRecording.saved.goto"] {
            XCTAssertTrue(russian[key].lowercased().contains("закладк"), key)
            XCTAssertFalse(russian[key].lowercased().contains("метк"), key)
            XCTAssertTrue(english[key].lowercased().contains("bookmark"), key)
        }
        XCTAssertEqual(russian["polkaRecording.segment.previous"], "Предыдущий отрезок")
        XCTAssertEqual(russian["polkaRecording.segment.next"], "Следующий отрезок")
        XCTAssertEqual(russian["polkaPiece.noOwnPhrases"], "Своих фраз нет")
        XCTAssertEqual(russian["polkaPiece.clear"], "Снять место")
    }
}
