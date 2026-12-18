import XCTest

@testable import MotiffLab

/// The overview strip's words (kit rules, «Полоса всей пьесы», 17.12; canvas C-01…C-08; PolkaStripWords): the place with
/// its bar count, what sounds of it, where the cursor stands to it, the cursor's bar of the piece's and the bars on
/// screen, in Russian with its plural forms.
final class PolkaStripWordsTests: XCTestCase {
    private let russian = UIText(language: "ru")

    private func words(place: ClosedRange<Int>? = 10...13, sounds: ClosedRange<Int>? = nil, repeating: Bool = true,
                       cursor: PolkaStripWords.Cursor = .inside, cursorBar: Int? = 9, inView: ClosedRange<Int>? = 1...29,
                       piece: ClosedRange<Int>? = 1...106) -> PolkaStripWords {
        PolkaStripWords(place: place, sounds: sounds, repeating: repeating, cursor: cursor, cursorBar: cursorBar,
                        inView: inView, piece: piece, text: russian)
    }

    /// C-01, C-03: the place and its count; round, it sounds as it is.
    func testThePlaceIsNamedWithItsBarCount() {
        let shown = words()
        XCTAssertEqual(shown.place, PolkaStripWords.Line(name: "Место", bars: "такты 10–13 · 4 такта"))
        XCTAssertEqual(shown.sound, PolkaStripWords.Line(name: "Звучит по кругу это место"))
        XCTAssertFalse(shown.leads)
        XCTAssertEqual(words(place: 12...12).place.bars, "такт 12 · 1 такт")
        XCTAssertEqual(words(place: 1...8).place.bars, "такты 1–8 · 8 тактов")
        XCTAssertEqual(words(place: 1...21).place.bars, "такты 1–21 · 21 такт")
        XCTAssertEqual(words(repeating: false).sound.name, "Звучит один раз это место")
    }

    /// C-04: with «Такт до места» what sounds is named apart from the place, with its own count.
    func testWhatSoundsWithTheBarBeforeIsNamedApart() {
        let shown = words(sounds: 9...13)
        XCTAssertEqual(shown.place.bars, "такты 10–13 · 4 такта", "the place unchanged")
        XCTAssertEqual(shown.sound, PolkaStripWords.Line(name: "Звучит по кругу", bars: "такты 9–13 · 5 тактов"))
        XCTAssertTrue(shown.leads)
        XCTAssertEqual(words(sounds: 9...13, repeating: false).sound.name, "Звучит один раз")
    }

    /// C-06 and the kit's words: the cursor outside what sounds, round or once.
    func testTheCursorOutsideWhatSoundsIsSaid() {
        XCTAssertEqual(words(cursor: .after).sound.name, "Курсор за местом, повтор ждёт")
        XCTAssertEqual(words(cursor: .before).sound.name, "Курсор до места, войдёт в повтор")
        XCTAssertEqual(words(repeating: false, cursor: .after).sound.name, "Курсор вне места, звучит от него")
        XCTAssertFalse(words(sounds: 9...13, cursor: .before).leads, "the line says where the cursor is, not the bar before")
    }

    /// E-strip-1: nothing chosen, the piece sounds from the cursor.
    func testWithNoPlaceThePieceSoundsFromTheCursor() {
        let shown = words(place: nil, sounds: 9...13, cursor: .after)
        XCTAssertEqual(shown.place, PolkaStripWords.Line(name: "Место не выбрано"))
        XCTAssertEqual(shown.sound, PolkaStripWords.Line(name: "Звучит пьеса от курсора"))
        XCTAssertFalse(shown.leads)
    }

    /// C-01's right slot and VoiceOver's value; a pickup is «затакт»; E-strip-2: before the beats are read, none.
    func testTheCursorsBarAndTheBarsOnScreenOfThePiece() {
        let shown = words()
        XCTAssertEqual(shown.cursorBar, "такт 9")
        XCTAssertEqual(shown.ofBars, "из 106 тактов")
        XCTAssertEqual(shown.inView, "На экране такты 1–29 из 106")
        XCTAssertEqual(shown.ends?.first, "1")
        XCTAssertEqual(shown.ends?.last, "106")
        XCTAssertEqual(words(piece: 0...21).ofBars, "из 21 такта")
        XCTAssertEqual(words(piece: 0...21).ends?.first, "1", "the track's first bar is bar 1, a pickup before it")
        XCTAssertEqual(words(cursorBar: 0).cursorBar, "затакт")
        XCTAssertEqual(words(inView: 5...5).inView, "На экране такт 5 из 106")
        let unread = words(cursorBar: nil, inView: nil, piece: nil)
        XCTAssertNil(unread.cursorBar)
        XCTAssertNil(unread.ofBars)
        XCTAssertNil(unread.inView)
        XCTAssertNil(unread.ends)
    }

    func testTheCursorStandsInsideBeforeOrAfterWhatSounds() {
        XCTAssertEqual(PolkaStripWords.Cursor.of(1_000, in: 960..<1_920), .inside)
        XCTAssertEqual(PolkaStripWords.Cursor.of(480, in: 960..<1_920), .before)
        XCTAssertEqual(PolkaStripWords.Cursor.of(1_920, in: 960..<1_920), .after, "the place's end is past it")
        XCTAssertEqual(PolkaStripWords.Cursor.of(480, in: nil), .inside, "nothing chosen: the whole piece sounds")
    }
}
