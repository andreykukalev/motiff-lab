import XCTest

@testable import MotiffLab

/// What the light shelf says and offers (kit rules, «Полка „Место в центре“», 23.12; Andrei's design of 23.12): what
/// stands at the left of the first arrow, «+1 перед местом» while it is on and «Метка» while the place has a label; the three
/// hands in their order; a dimmed arrow's name says why; the arrows of a recording go to the saved segments; the place's
/// handles show only while the place's panel is open; the recording's time mark is a «Закладка»; a place from the pickup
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
        XCTAssertEqual(PolkaShelfArrow.name(russian["polkaRecording.segment.next"], why: russian["polkaRecording.segment.none"]),
                       "Следующий отрезок. Сохранённых отрезков нет")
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

    /// Kit rules, «Полка»; issue #1293: at the left of the arrow «+1 перед местом» stands while it is on and the label's sign
    /// while the place has a label, silent and sounding alike; B-09: the hidden notes' hints stand there alone.
    func testLeftOfTheArrowStandsOnlyWhatIsOn() {
        func items(placed: Bool = true, hidden: Bool = false, leadBar: Bool = false, labelled: Bool = false) -> [PolkaPieceShelfSlot.Item] {
            PolkaPieceShelfSlot.items(placed: placed, hidden: hidden, leadBar: leadBar, labelled: labelled)
        }
        XCTAssertEqual(items(), [], "no label yet: it is put from the place's panel")
        XCTAssertEqual(items(labelled: true), [.label])
        XCTAssertEqual(items(leadBar: true), [.leadBar])
        XCTAssertEqual(items(leadBar: true, labelled: true), [.leadBar, .label])
        XCTAssertEqual(items(hidden: true, leadBar: true, labelled: true), [.hints])
        XCTAssertEqual(items(placed: false, leadBar: true, labelled: true), [], "no place, nothing of a place")
    }

    /// Kit rules, «Порядок на полке»: nothing moves as a state changes, what is not there leaves its place empty.
    func testEachSignLeftOfTheArrowKeepsItsPlace() {
        func places(_ items: [PolkaPieceShelfSlot.Item], _ room: CGFloat, open: Bool = false) -> [PolkaPieceShelfSlot.Item?] {
            PolkaPieceShelfSlot.places(items, in: room, open: open).signs
        }
        for (room, width) in [(128, 64), (115, 44), (88, 44)] as [(CGFloat, CGFloat)] {
            XCTAssertEqual(places([.leadBar, .label], room), [.leadBar, .label])
            XCTAssertEqual(places([.leadBar], room), [.leadBar, nil])
            XCTAssertEqual(places([.label], room), [nil, .label])
            XCTAssertEqual(PolkaPieceShelfSlot.places([.label], in: room, open: false).width, width)
        }
        XCTAssertEqual(places([.leadBar, .label], 64), [.leadBar], "no room for two: the bar that is heard")
        XCTAssertEqual(places([.leadBar, .label], 64, open: true), [.label], "what «Метка приёма» hangs from stays")
        XCTAssertEqual(places([.label], 64), [.label])
        XCTAssertEqual(places([.hints], 128), [.hints])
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
