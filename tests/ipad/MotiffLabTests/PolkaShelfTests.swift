import XCTest

@testable import MotiffLab

/// The light shelf of «Лист на пюпитре» (kit rules of 21.12 and «Семь правок» of 23.12; brief 6.8.4 item 13; Andrei's
/// answers of 21.12): at the notes Play stands exactly in the shelf's middle in every state, at a recording the whole
/// set does; short of room the shelf is two rows, `size.shelf-portrait` high, no target smaller and nothing off the
/// shelf (canvas P-01, PS-08, R-07); the hand is always there and goes both, left, right, both; «+1 перед местом» and
/// the metronome have each its own slot; the arrows go to the neighbouring own phrase (the saved segment, on a
/// recording); the place's handles show only while the place's panel is open; the recording's time mark is a
/// «Закладка»; a dimmed arrow's name says why; a place from the pickup is «с затакта по такт N».
final class PolkaShelfTests: XCTestCase {
    // MARK: - The notes' shelf

    private let reach = PolkaSize.reach
    /// The arrows with Play between them, as PolkaShelfTransport measures.
    private let transport = CGSize(width: 2 * PolkaSize.reach + 2 * PolkaSpace.md + PolkaMeasure.playCircle, height: PolkaMeasure.playCircle)
    /// The notes' set as it measures: the arrows with Play, «Повтор», the hand with «− N +»; and with the number alone.
    private var set: [CGSize] { [transport, CGSize(width: 64, height: 64), CGSize(width: 256, height: 64)] }
    private var narrowSet: [CGSize] { [transport, CGSize(width: 64, height: 64), CGSize(width: 140, height: 64)] }
    private let slots = CGSize(width: 136, height: 64)
    private let tools = CGSize(width: 128, height: 64)
    /// The left group: nothing chosen, the place's block, the block with «Метка» after it, a long name in a large text.
    private let places = [CGSize.zero, CGSize(width: 224, height: 64), CGSize(width: 308, height: 64), CGSize(width: 308, height: 84)]

    private func notes(_ width: CGFloat, leading: CGSize = .zero) -> PolkaShelfLayout.Plan {
        PolkaShelfLayout.plan(width: width, middle: .firstGroup,
                              sizes: .init(reserve: PolkaPieceShelf.reserve, leading: leading, held: slots, trailing: tools,
                                           centre: set, narrow: narrowSet))
    }

    /// The kit's «кнопка звука ровно посередине и не двигается ни в одном состоянии»: the 11-inch and the 13-inch iPad
    /// in landscape.
    func testPlayStandsInTheMiddleOfTheShelfInEveryState() {
        for width in [1_180, 1_194, 1_210, 1_366] as [CGFloat] {
            for leading in places {
                let plan = notes(width, leading: leading)
                XCTAssertEqual(plan.centre[0].midX, width / 2, accuracy: 1, "Play's middle at \(width) beside \(leading)")
                XCTAssertEqual(plan.size.height, max(PolkaSize.shelf, leading.height), "one row at \(width)")
                XCTAssertGreaterThanOrEqual(plan.trailing.minX - plan.centre[2].maxX, PolkaShelfLayout.gap, "«+» clear of «Инструменты»")
                XCTAssertGreaterThanOrEqual(plan.centre[0].minX - plan.held.maxX, PolkaShelfLayout.gap)
            }
        }
    }

    /// Portrait, half the screen and the smaller iPads in landscape, 1133, 1080 and 1024 (kit: «цели не уменьшаются»): the same two rows with a place and
    /// without one, the set in the middle as one group (P-01, PS-08).
    func testShortOfRoomTheShelfIsTwoRowsInEveryState() {
        for width in [1_133, 1_080, 1_024, 834, 820, 744, 590, 585] as [CGFloat] {
            let clean = notes(width)
            XCTAssertEqual(clean.size.height, PolkaSize.shelfPortrait, "two rows at \(width)")
            for leading in places.dropLast() {
                let plan = notes(width, leading: leading)
                XCTAssertEqual(plan.size, clean.size, "the rows do not depend on what is chosen, \(width)")
                XCTAssertEqual(plan.centre, clean.centre, "nothing in the set moves, \(width)")
                XCTAssertEqual(plan.held, clean.held)
                XCTAssertEqual(plan.trailing, clean.trailing)
            }
            XCTAssertEqual((clean.centre[0].minX + clean.centre[2].maxX) / 2, width / 2, accuracy: 1, "the set in the middle, \(width)")
            XCTAssertGreaterThanOrEqual(clean.centre[0].minY, clean.trailing.maxY, "the set under the sides")
            XCTAssertEqual(clean.centre[2].width, 256, "the speed is «− N +» at \(width)")
        }
    }

    func testNoTargetIsSmallerNothingOverlapsAndNothingLeavesTheShelf() {
        for width in [1_366, 1_180, 1_133, 1_080, 1_024, 834, 590, 500, 375, 320] as [CGFloat] {
            for leading in places {
                let plan = notes(width, leading: leading)
                let shown = plan.frames.filter { $0.width > 0 }
                for (index, frame) in shown.enumerated() {
                    XCTAssertGreaterThanOrEqual(frame.height, reach, "\(width)")
                    XCTAssertTrue(CGRect(origin: .zero, size: plan.size).contains(frame), "\(frame) on the shelf at \(width)")
                    for other in shown.dropFirst(index + 1) {
                        XCTAssertTrue(frame.intersection(other).isEmpty, "\(frame) and \(other) at \(width)")
                    }
                }
                XCTAssertEqual(plan.held.size, slots, "\(width)")
                XCTAssertEqual(plan.trailing.size, tools, "\(width)")
                XCTAssertEqual(Array(plan.centre.prefix(2)).map(\.size), Array(set.prefix(2)), "\(width)")
                XCTAssertTrue([set[2], narrowSet[2]].contains(plan.centre[2].size), "\(width)")
            }
        }
    }

    /// The left group gives way, never the set: what is after the block comes nearer to it, the block with its cross and
    /// a whole «Метка» always having their room.
    func testALongLeftGroupGivesWayToTheSet() {
        let plan = notes(1_180, leading: CGSize(width: 400, height: 64))
        XCTAssertLessThanOrEqual(plan.leading.maxX, plan.held.minX - PolkaShelfLayout.gap)
        XCTAssertGreaterThanOrEqual(plan.leading.width, PolkaPieceShelf.reserve)
        XCTAssertEqual(PolkaPieceShelf.reserve, PolkaPlaceBlock.notesWidth + PolkaSpace.sm + reach)
    }

    // MARK: - The recording's shelf

    /// R-07: the recording's set (the arrows with Play, «Повтор», «Отсюда» and «Досюда», the speed) in the middle of one
    /// row, else under the sides, its speed the number alone where that saves a row.
    func testTheRecordingsSetIsInTheMiddleAndInHalfTheScreenItsSpeedIsTheNumberAlone() {
        let recording = [transport, CGSize(width: 64, height: 64), CGSize(width: 136, height: 64),
                         CGSize(width: 192, height: 64)]
        let narrow = Array(recording.dropLast()) + [CGSize(width: 76, height: 64)]
        func plan(_ width: CGFloat) -> PolkaShelfLayout.Plan {
            PolkaShelfLayout.plan(width: width, middle: .set,
                                  sizes: .init(reserve: 176, leading: CGSize(width: 176, height: 64),
                                               trailing: CGSize(width: 224, height: 64), centre: recording, narrow: narrow))
        }
        func middle(_ plan: PolkaShelfLayout.Plan) -> CGFloat { (plan.centre[0].minX + plan.centre[3].maxX) / 2 }

        let landscape = plan(1_194)
        XCTAssertEqual(landscape.size.height, PolkaSize.shelf, "landscape: one row")
        XCTAssertEqual(middle(landscape), 597, accuracy: 1)

        let portrait = plan(834)
        XCTAssertEqual(portrait.size.height, PolkaSize.shelfPortrait, "portrait: the sides, then the set in one row")
        XCTAssertEqual(portrait.centre[3].width, 192, "with room for it the speed is «− N +»")
        XCTAssertEqual(middle(portrait), 417, accuracy: 1)

        let half = plan(590)
        XCTAssertEqual(half.size.height, PolkaSize.shelfPortrait, "half the screen: two rows still")
        XCTAssertEqual(half.centre[3].width, 76, "the speed's number alone")
        XCTAssertEqual(half.centre[2].size, recording[2], "«Отсюда» and «Досюда», both, their size kept")

        let third = plan(375)
        XCTAssertEqual(third.centre[3].width, 192, "narrower than the set at its least: its groups whole, on rows of their own")
        XCTAssertEqual(third.frames.count, 7, "nothing leaves the shelf")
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

    func testTheLeadBarIsOnTheShelfOnlyWhileItSoundsABar() {
        let beats = BarBeats(marks: (1...8).flatMap { bar in
            (1...3).map { beat in BarBeats.Mark(at: Double((bar - 1) * 1_440 + (beat - 1) * 480), place: BarBeat(bar: bar, beat: beat)) }
        })
        XCTAssertTrue(PolkaPieceShelf.leadBarShown(on: true, placeStart: 5, beats: beats))
        XCTAssertFalse(PolkaPieceShelf.leadBarShown(on: false, placeStart: 5, beats: beats), "off: only in the place's panel")
        XCTAssertFalse(PolkaPieceShelf.leadBarShown(on: true, placeStart: nil, beats: beats), "no place: a clean shelf")
        XCTAssertFalse(PolkaPieceShelf.leadBarShown(on: true, placeStart: 1, beats: beats), "no bar before the place: nothing sounds")
    }

    /// Kit of 23.12: «два своих места по 64: ближе к стрелке метроном, дальше «+1 перед местом»; пустыми они свободны».
    func testEachOfTheTwoSlotsKeepsItsPlaceWhateverTheOtherDoes() {
        XCTAssertEqual(PolkaPieceShelfSlots.items(leadBar: true, metronome: true), [.leadBar, .metronome])
        XCTAssertEqual(PolkaPieceShelfSlots.items(leadBar: false, metronome: true), [nil, .metronome])
        XCTAssertEqual(PolkaPieceShelfSlots.items(leadBar: true, metronome: false), [.leadBar, nil])
        XCTAssertEqual(PolkaPieceShelfSlots.items(leadBar: false, metronome: false), [nil, nil])
    }

    /// Kit of 23.12, the order Andrei's of that day: a touch goes both, left, right, both; the letter names the hand the app plays.
    func testATouchOfTheHandGoesToTheNextOneAndItsLetterNamesTheHandThatSounds() {
        XCTAssertEqual(PolkaPieceHandButton.next(after: .both), .left)
        XCTAssertEqual(PolkaPieceHandButton.next(after: .left), .right)
        XCTAssertEqual(PolkaPieceHandButton.next(after: .right), .both)

        XCTAssertEqual(PolkaPieceHandButton.alone(.left, apart: true), .left)
        XCTAssertEqual(PolkaPieceHandButton.alone(.right, apart: true), .right)
        XCTAssertNil(PolkaPieceHandButton.alone(.both, apart: true), "both hands: no letter")
        XCTAssertNil(PolkaPieceHandButton.alone(.left, apart: false), "the hands cannot be heard apart")

        let russian = UIText(language: "ru")
        XCTAssertEqual(russian["polkaPiece.hands.letter.left"], "Л")
        XCTAssertEqual(russian["polkaPiece.hands.letter.right"], "П")
        XCTAssertEqual(russian.format("polkaPiece.hands.spoken", russian["polkaPiece.hands.right"]), "Руки: Правая. Сменить", "PS-01")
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

    /// Kit rules of 22.12; canvas PS-02…PS-04: VoiceOver's one rule for a place from the pickup, in the block, the
    /// strip and the panel; what the screen writes of it is `barsSpan` (BarCaptionsTests).
    func testAPlaceFromThePickupIsSaidFromThePickupToItsLastBar() {
        let russian = UIText(language: "ru")
        let english = UIText(language: "en")
        XCTAssertEqual(barsText(0, 4, russian), "с затакта по такт 4")
        XCTAssertEqual(barsText(0, 4, english), "from the pickup to bar 4")
        XCTAssertEqual(barsText(0, 0, russian), "затакт")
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
