import XCTest

@testable import MotiffLab

/// «Работа музыканта становится опорой» (brief 7.1 rule 19, 7.33; kit rules, «Работа музыканта как опора»): where
/// something is missing the app says what in two to four words and gives the action right there, with no instruction,
/// promise, count or praise. Here the words of every such line and of its action, in Russian and English, and the one
/// reason of «no place» (`PolkaNoPlaceLine`). The look is PolkaMissingLine's, checked on the device.
final class PolkaMissingWordsTests: XCTestCase {
    private let russian = UIText.of("ru")
    private let english = UIText.of("en")

    /// The lines of what is missing: the key, and its Russian and English words.
    private let lines = [
        ("polkaPiece.strip.noPlace", "Место не выбрано", "No place chosen"),
        ("polkaPiece.noOwnPhrases", "Своих фраз нет", "No phrases of your own"),
        ("polkaPiece.chords.none", "Аккорд не найден", "No chord found"),
        ("polkaRecording.segment.none", "Сохранённых отрезков нет", "No saved segments"),
        ("polkaRecording.segment.unset", "Отрезок не задан", "No segment set"),
        ("polkaRecording.segment.endUnset", "Конец не задан", "The end is not set"),
        ("polkaLibrary.labels.none", "Меток нет", "No labels"),
        ("polkaIntake.toPiece.none", "Пьес с нотами нет", "No pieces with notes"),
    ]

    func testWhatIsMissingIsSaidInTwoToFourWordsWithNoInstructionPromiseOrCount() {
        let unwanted = ["сначала", "пока", "нажмите", "коснитесь", "first", "yet", "press", "tap"]
        for (key, inRussian, inEnglish) in lines {
            XCTAssertEqual(russian[key], inRussian, key)
            XCTAssertEqual(english[key], inEnglish, key)
            XCTAssertTrue((2...4).contains(inRussian.split(separator: " ").count), inRussian)
            for words in [inRussian, inEnglish] {
                XCTAssertFalse(words.hasSuffix("."), words)
                XCTAssertFalse(words.contains(where: \.isNumber), words)
                XCTAssertFalse(unwanted.contains { words.lowercased().contains($0) }, words)
            }
        }
    }

    /// The action under a line names what it does, the same words wherever it stands: «Выбрать такт, где курсор»
    /// under «Место не выбрано», «Поставить границу» under «Своих фраз нет» (the panels, the phrases' list, the notice).
    func testTheActionsUnderTheLinesAreNamedOnce() {
        XCTAssertEqual(russian["polkaPiece.notes.chooseBar"], "Выбрать такт, где курсор")
        XCTAssertEqual(english["polkaPiece.notes.chooseBar"], "Choose the bar with the playhead")
        XCTAssertEqual(russian["polkaPiece.fingers.markPhrase"], "Поставить границу")
        XCTAssertEqual(english["polkaPiece.fingers.markPhrase"], "Set a boundary")
    }

    /// A row that is the place's takes its reason from the one place that words it; with a place it has none.
    func testWithNoPlaceARowSaysSoAndWithOneItCanAct() {
        XCTAssertEqual(PolkaNoPlaceLine.waits(nil, russian), "Место не выбрано")
        XCTAssertEqual(PolkaNoPlaceLine.waits(nil, english), "No place chosen")
        XCTAssertNil(PolkaNoPlaceLine.waits(ScoreSelection(onset: 1_920, end: 2_400, firstBar: 5, lastBar: 5), russian))
    }

    /// What a recording's segment lacks for «Повтор» and for saving it.
    func testASegmentLacksItselfOrItsEnd() {
        XCTAssertEqual(PolkaSegmentLacks.words(nil, russian), "Отрезок не задан")
        XCTAssertEqual(PolkaSegmentLacks.words(RecordingSegment(start: 1_000, end: nil), russian), "Конец не задан")
        XCTAssertNil(PolkaSegmentLacks.words(RecordingSegment(start: 1_000, end: 3_000), russian))
    }

    /// The takes' lock (canvas O-03): at an own phrase or part the words name it, «у фразы 2».
    func testTheTakesLockNamesTheOwnPhraseOrPart() {
        XCTAssertTrue(russian.format("polkaPiece.takes.note.phrase", "2").hasPrefix("Записи лежат у фразы 2 и остаются на этом iPad."))
        XCTAssertTrue(russian.format("polkaPiece.takes.note.part", "2б").hasPrefix("Записи лежат у части 2б "))
        XCTAssertTrue(english.format("polkaPiece.takes.note.phrase", "2").hasPrefix("Takes stay with phrase 2 "))
        XCTAssertTrue(english.format("polkaPiece.takes.note.part", "2b").hasPrefix("Takes stay with part 2b "))
        XCTAssertTrue(russian["polkaPiece.takes.note"].hasPrefix("Записи лежат у этого места "))
    }
}
