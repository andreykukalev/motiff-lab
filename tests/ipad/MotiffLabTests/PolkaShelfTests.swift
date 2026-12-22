import XCTest

@testable import MotiffLab

/// The light shelf of «Лист на пюпитре» (kit rules of 21.12; brief 6.8.4 item 13; Andrei's answers of 21.12): the
/// centre's set stands in the middle and is the same whatever the sides hold; short of room the sides go in a row over
/// it and its groups on to further rows, nothing leaves the shelf; the arrows go to the neighbouring own phrase (the
/// saved segment, on a recording); «Такт до места» and the hand show on the shelf only while they are on; the place's
/// handles show only while the place's panel is open; the recording's time mark is a «Закладка». Kit rules of 22.12
/// («Ответы агенту реализации»; canvas R-07, B-01, PS-02…PS-04): two rows in portrait and in half the screen, the speed
/// its number alone there; a dimmed arrow's name says why; a place from the pickup is «с затакта по такт N».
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

    /// R-07: the recording's centre (the arrows with Play, «Повтор», «Отсюда» and «Досюда», the speed) under the sides.
    func testInHalfTheScreenTheSpeedIsItsNumberAloneAndTheShelfStaysTwoRows() {
        let recording = [CGSize(width: 228, height: 76), CGSize(width: 64, height: 64), CGSize(width: 104, height: 60),
                         CGSize(width: 216, height: 64)]
        let narrow = Array(recording.dropLast()) + [CGSize(width: 88, height: 64)]
        let sides = (leading: CGSize(width: 176, height: 64), trailing: CGSize(width: 216, height: 64))
        func plan(_ width: CGFloat, narrow: [CGSize]?) -> PolkaShelfLayout.Plan {
            PolkaShelfLayout.plan(width: width, reserve: 176, leading: sides.leading, trailing: sides.trailing, centre: recording,
                                  narrow: narrow, gap: 12)
        }
        let twoRows = PolkaSize.reach + PolkaSize.play

        let portrait = plan(802, narrow: narrow)
        XCTAssertEqual(portrait.size.height, twoRows, "portrait, 834: the sides, then the centre in one row")
        XCTAssertEqual(portrait.frames[5].width, 216, "with room for it the speed is «− N +»")

        let half = plan(558, narrow: narrow)
        XCTAssertEqual(half.size, CGSize(width: 558, height: twoRows), "half the screen, 590: two rows still")
        XCTAssertEqual(half.frames[0], CGRect(x: 0, y: 0, width: 176, height: 64))
        XCTAssertEqual(half.frames[1], CGRect(x: 342, y: 0, width: 216, height: 64), "the bookmark, «Отрезки», «Звук записи»")
        XCTAssertEqual(half.frames[2], CGRect(x: 19, y: 64, width: 228, height: 76))
        XCTAssertEqual(half.frames[3], CGRect(x: 259, y: 70, width: 64, height: 64))
        XCTAssertEqual(half.frames[4], CGRect(x: 335, y: 72, width: 104, height: 60), "«Отсюда» and «Досюда», both, their size kept")
        XCTAssertEqual(half.frames[5], CGRect(x: 451, y: 70, width: 88, height: 64), "the speed's number alone")
        XCTAssertEqual(plan(558, narrow: nil).size.height, twoRows + PolkaSize.reach, "a centre with no lesser form takes a row more")

        let third = plan(343, narrow: narrow)
        XCTAssertEqual(third.frames[5].width, 216, "narrower than the centre at its least: its groups whole, on rows of their own")
        XCTAssertEqual(third.frames.count, 6, "nothing leaves the shelf")

        // The notes' shelf folds by the same rule.
        let notes = PolkaShelfLayout.plan(width: 500, reserve: 180, leading: block, trailing: chips, centre: centre,
                                          narrow: Array(centre.dropLast()) + [CGSize(width: 88, height: 64)], gap: 12)
        XCTAssertEqual(notes.size.height, twoRows)
        XCTAssertEqual(notes.frames[4], CGRect(x: 364, y: 70, width: 88, height: 64))
    }

    // MARK: - The arrows

    /// Kit rules of 22.12, B-01, B-02: a dimmed arrow's name says why; one that has where to go keeps its name.
    func testADimmedArrowsNameSaysWhy() {
        let russian = UIText(language: "ru")
        let dimmed = PolkaShelfTransport.Arrow(title: russian["polkaPiece.previous"], hint: russian["polkaPiece.noOwnPhrases"],
                                               dimmed: true) {}
        XCTAssertEqual(dimmed.name, "Предыдущая фраза. Своих фраз нет")
        XCTAssertEqual(PolkaShelfTransport.Arrow(title: russian["polkaPiece.next"]) {}.name, "Следующая фраза")
        let segment = PolkaShelfTransport.Arrow(title: russian["polkaRecording.segment.next"],
                                                hint: russian["polkaRecording.segment.none"], dimmed: true) {}
        XCTAssertEqual(segment.name, "Следующий отрезок. Сохранённых отрезков нет")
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

    func testTheMetronomeIsOnTheShelfOnlyWhileItIsOnAndInstrumentsAlways() {
        XCTAssertEqual(PolkaPieceShelfTools.items(metronomeOn: false), [.tools], "off: in the place's panel and in «Инструменты»")
        XCTAssertEqual(PolkaPieceShelfTools.items(metronomeOn: true), [.metronome, .tools])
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
        XCTAssertEqual(russian["polkaRecording.mark.spoken"], "Закладка: поставить в точке курсора", "R-01…R-07")
    }

    /// Kit rules of 22.12; canvas PS-02…PS-04: one rule for a place from the pickup, in the block, the strip, the panel
    /// and for VoiceOver.
    func testAPlaceFromThePickupIsSaidFromThePickupToItsLastBar() {
        let russian = UIText(language: "ru")
        let english = UIText(language: "en")
        XCTAssertEqual(barsText(0, 4, russian), "с затакта по такт 4")
        XCTAssertEqual(barsText(0, 4, russian, short: true), "с затакта по 4", "the place block's second line")
        XCTAssertEqual(barsText(0, 4, english), "from the pickup to bar 4")
        XCTAssertEqual(barsText(0, 4, english, short: true), "from the pickup to 4")
        XCTAssertEqual(barsText(0, 0, russian, short: true), "затакт")
        XCTAssertEqual(barsText(5, 8, russian, short: true), barsText(5, 8, russian), "only the pickup's words have a short form")
        XCTAssertEqual(russian.format("polkaPiece.addBar.hintFrom", barsText(0, 5, russian)), "Место станет с затакта по такт 5", "PS-04")
        XCTAssertEqual(russian.format("polkaPiece.place.spoken", barsText(0, 4, russian)), "Выбрано: с затакта по такт 4")
    }

    /// Canvas of 22.12: «Ещё» names what it holds (129 boards); B-145: a segment with no end.
    func testVoiceOversNamesOfMoreAndOfAnOpenSegment() {
        let russian = UIText(language: "ru")
        XCTAssertEqual(russian["polkaPiece.more"], "Ещё: о пьесе, источники нот, настройки")
        XCTAssertEqual(russian.format("polkaRecording.open.spoken", "0:12,4"), "Выбрано: с 0:12,4, конец не задан")
        XCTAssertEqual(UIText(language: "en").format("polkaRecording.open.spoken", "0:12.4"), "Chosen: from 0:12.4, the end is not set")
    }
}
