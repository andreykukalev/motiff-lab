import XCTest

@testable import MotiffLab

/// What the light shelf says and offers (kit rules, «Полка „Место в центре“»): «+1 перед местом» in the place while it is on; the three
/// hands in their order; a dimmed arrow's name says why; the arrows of a recording go to its bookmarks; the place's
/// handles show only while the place's panel is open; a recording has «Участок» and «Закладка»; a place from the pickup
/// is «с затакта по такт N». Where everything stands is PolkaShelfLayoutTests'.
final class PolkaShelfTests: XCTestCase {
    // MARK: - The arrows

    /// Kit rules of 22.12, B-01, B-02: a dimmed arrow's name says why; one that has where to go keeps its name.
    func testADimmedArrowsNameSaysWhy() {
        let russian = UIText(language: "ru")
        XCTAssertEqual(PolkaShelfArrow.name(russian["polkaPiece.previous"], why: russian["polkaPiece.noOwnPhrases"]),
                       "Предыдущая фраза. Своих фраз нет")
        XCTAssertEqual(PolkaShelfArrow.name(russian["polkaPiece.next"], why: russian["polkaPiece.lastPhrase"]),
                       "Следующая фраза. Это последняя фраза")
        XCTAssertEqual(PolkaShelfArrow.name(russian["polkaPiece.next"], why: nil), "Следующая фраза")
        XCTAssertEqual(PolkaShelfArrow.name(russian["polkaRecording.bookmark.next"], why: russian["polkaRecording.bookmark.last"]),
                       "Следующая закладка. Дальше закладок нет")
    }

    /// Kit rules, «Запись: участок и закладки» (test 50): from the cursor to the nearest bookmark on that side; from a chosen one to the
    /// one beside it; nothing past the last.
    func testOnARecordingAnArrowGoesToTheNeighbouringBookmark() {
        func entry(_ start: Int, _ end: Int?) -> RecordingWorkAnswer.Segment {
            RecordingWorkAnswer.Segment(id: String(start), name: nil, startMs: start, endMs: end, createdAt: "")
        }
        var entries = [entry(1_000, 2_000), entry(4_000, 8_000), entry(9_000, nil)]
        func go(_ chosen: Int?, _ cursor: Int = 0, after: Bool) -> Int? {
            PolkaRecordingBookmarks.neighbour(of: chosen, cursor: cursor, in: entries, after: after)
        }
        XCTAssertEqual(go(1, after: true), 2)
        XCTAssertEqual(go(1, 4_500, after: false), 0, "past the chosen one's start, still the one before it")
        XCTAssertNil(go(nil, 9_000, after: true), "the last one")
        XCTAssertNil(go(0, 1_500, after: false))
        XCTAssertEqual(go(nil, 5_000, after: true), 2, "none chosen: from where the sound is")
        XCTAssertEqual(go(nil, 5_000, after: false), 1)
        XCTAssertNil(go(nil, 1_000, after: false), "at the first one's start there is none before")

        entries.insert(entry(6_000, nil), at: 2)
        XCTAssertEqual(go(1, 4_000, after: true), 2, "a mark within the chosen one")
        XCTAssertEqual(go(1, 6_000, after: true), 3, "and on from it")
        XCTAssertEqual(go(1, 7_000, after: false), 2, "back to it")
        XCTAssertEqual(go(1, 6_000, after: false), 0, "and back past it")
        entries = []
        XCTAssertNil(go(nil, after: true))
    }

    // MARK: - What is on

    /// NE-27…NE-29: «+1 · с 4.» stands in the place itself, only while the bar before it sounds.
    func testTheLeadBarIsInThePlaceOnlyWhileItSoundsABar() {
        let beats = BarBeats(marks: (1...8).flatMap { bar in
            (1...3).map { beat in BarBeats.Mark(at: Double((bar - 1) * 1_440 + (beat - 1) * 480), place: BarBeat(bar: bar, beat: beat)) }
        })
        XCTAssertEqual(PolkaPieceShelf.leadBar(on: true, placeStart: 5, beats: beats), 4)
        XCTAssertNil(PolkaPieceShelf.leadBar(on: false, placeStart: 5, beats: beats), "off: only in the place's panel")
        XCTAssertNil(PolkaPieceShelf.leadBar(on: true, placeStart: nil, beats: beats), "no place: a clean shelf")
        XCTAssertNil(PolkaPieceShelf.leadBar(on: true, placeStart: 1, beats: beats), "no bar before the place: nothing sounds")
        let russian = PolkaPlaceWords(text: UIText(language: "ru")).leadBar(21)
        XCTAssertEqual(russian.shown, "+1 · с 21.")
        XCTAssertEqual(russian.spoken, "Включён «+1 перед местом», звучит с такта 21")
        XCTAssertEqual(PolkaPlaceWords(text: UIText(language: "en")).leadBar(21).shown, "+1 · from 21.")
    }

    /// Issue #1200: the left hand, both, the right, as they lie on the keyboard.
    func testTheThreeHandsStandInTheOrderOfTheKeyboardAndTheOneThatSoundsIsChosen() {
        XCTAssertEqual(PolkaPieceHands.order, [.left, .both, .right])
        for hands in PlayerHands.allCases {
            XCTAssertEqual(PolkaPieceHands.sounding(hands, apart: true), hands)
            XCTAssertEqual(PolkaPieceHands.sounding(hands, apart: false), .both, "the hands cannot be heard apart")
        }
        let names = ["ru": ["Левая рука", "Обе руки", "Правая рука"], "en": ["Left hand", "Both hands", "Right hand"]]
        for (language, spoken) in names {
            let text = UIText(language: language)
            XCTAssertEqual(PolkaPieceHands.order.map { text["polkaPiece.hands.\($0.rawValue).spoken"] }, spoken)
        }
    }

    func testThePlacesHandlesShowOnlyWhileThePageIsToldSo() {
        var rules = InputRules()
        XCTAssertEqual(rules.page["placeHandles"] as? Bool, true, "as before, where no panel decides")
        rules.placeHandles = false
        XCTAssertEqual(rules.page["placeHandles"] as? Bool, false, "the place's panel is closed")
    }

    // MARK: - Words

    /// Kit rules, «Запись: участок и закладки»: the segment is «участок», one kept «закладка».
    func testARecordingHasSegmentsAndBookmarks() {
        let russian = UIText(language: "ru")
        XCTAssertEqual(russian["polkaRecording.cycle"], "Цикл")
        XCTAssertEqual(russian["polkaRecording.bookmark.previous"], "Предыдущая закладка")
        XCTAssertEqual(russian["polkaRecording.segment.clear"], "Снять участок")
        XCTAssertEqual(russian["polkaPiece.noOwnPhrases"], "Своих фраз нет")
        XCTAssertEqual(russian["polkaPiece.clear"], "Снять место")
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
        XCTAssertEqual(russian.format("polkaPiece.newPlace", barsText(0, 4, russian)), "Место: с затакта по такт 4")
    }

    /// Canvas of 22.12: «Ещё» names what it holds (129 boards); B-145: a segment with no end.
    func testVoiceOversNamesOfMoreAndOfAnOpenSegment() {
        let russian = UIText(language: "ru")
        XCTAssertEqual(russian["polkaPiece.more"], "Ещё: о пьесе, источники нот, настройки")
        XCTAssertEqual(russian.format("polkaRecording.open.spoken", "0:12,4"), "Участок: с 0:12,4, конец не задан")
        XCTAssertEqual(UIText(language: "en").format("polkaRecording.open.spoken", "0:12.4"), "The segment: from 0:12.4, the end is not set")
    }
}
