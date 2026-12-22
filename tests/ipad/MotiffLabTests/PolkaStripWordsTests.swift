import XCTest

@testable import MotiffLab

/// The whole-piece strip's words (kit rules, «Лист на пюпитре»; canvas PS-03; PolkaStripWords): the open strip's one
/// line (the place's bars, the cursor's bar of the piece's) and VoiceOver's value: the bars on screen, the place with
/// its bar count, what sounds of it, where the cursor stands to it and the pages in view, in Russian with its plural
/// forms.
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
        XCTAssertEqual(words(sounds: 9...13, repeating: false).sound.name, "Звучит один раз")
    }

    /// C-06 and the kit's words: the cursor outside what sounds, round or once.
    func testTheCursorOutsideWhatSoundsIsSaid() {
        XCTAssertEqual(words(cursor: .after).sound.name, "Курсор за местом, повтор ждёт")
        XCTAssertEqual(words(cursor: .before).sound.name, "Курсор до места, войдёт в повтор")
        XCTAssertEqual(words(repeating: false, cursor: .after).sound.name, "Курсор вне места, звучит от него")
        XCTAssertNil(words(sounds: 9...13, cursor: .before).sound.bars, "the line says where the cursor is, not the bar before")
    }

    /// E-strip-1: nothing chosen, the piece sounds from the cursor.
    func testWithNoPlaceThePieceSoundsFromTheCursor() {
        let shown = words(place: nil, sounds: 9...13, cursor: .after)
        XCTAssertEqual(shown.place, PolkaStripWords.Line(name: "Место не выбрано"))
        XCTAssertEqual(shown.sound, PolkaStripWords.Line(name: "Звучит пьеса от курсора"))
        XCTAssertNil(shown.line.place, "the open strip's line has the cursor alone")
        XCTAssertEqual(shown.line.spoken, "курсор в такте 9 из 106")
    }

    /// PS-03's line: «такты 10–13 · курсор в такте 9 из 106»; a pickup is «затакт» (E-strip-5); E-strip-2: before the
    /// beats are read, no cursor's bar and no bars on screen.
    func testTheOpenStripsLineIsThePlaceAndTheCursorsBarOfThePiece() {
        let shown = words()
        XCTAssertEqual(shown.line, PolkaStripLine(name: nil, place: "такты 10–13", cursor: "курсор в такте 9 из 106"))
        XCTAssertEqual(shown.line.spoken, "такты 10–13, курсор в такте 9 из 106")
        XCTAssertEqual(words(place: 12...12).line.place, "такт 12")
        XCTAssertEqual(words(cursorBar: 0).line.cursor, "курсор в затакте")
        XCTAssertEqual(words(cursorBar: 21, piece: 0...21).line.cursor, "курсор в такте 21 из 21")
        XCTAssertEqual(shown.inView, "На экране такты 1–29 из 106")
        XCTAssertEqual(words(inView: 5...5).inView, "На экране такт 5 из 106")
        let unread = words(cursorBar: nil, inView: nil, piece: nil)
        XCTAssertNil(unread.line.cursor)
        XCTAssertNil(unread.inView)
    }

    /// The page band under the notes is gone (brief, PR 2 item 4): the pages are said with the strip, last in its value.
    func testVoiceOversValueEndsWithThePagesInView() {
        XCTAssertEqual(words().spoken(pages: "страница 1 из 4"),
                       "На экране такты 1–29 из 106. Место, такты 10–13 · 4 такта. Звучит по кругу это место. курсор в такте 9 из 106. страница 1 из 4")
        XCTAssertEqual(words(place: nil, cursorBar: nil, inView: nil, piece: nil).spoken(pages: ""),
                       "Место не выбрано. Звучит пьеса от курсора", "before the pages and the beats are read, neither is said")
    }

    func testTheCursorStandsInsideBeforeOrAfterWhatSounds() {
        XCTAssertEqual(PolkaStripWords.Cursor.of(1_000, in: 960..<1_920), .inside)
        XCTAssertEqual(PolkaStripWords.Cursor.of(480, in: 960..<1_920), .before)
        XCTAssertEqual(PolkaStripWords.Cursor.of(1_920, in: 960..<1_920), .after, "the place's end is past it")
        XCTAssertEqual(PolkaStripWords.Cursor.of(480, in: nil), .inside, "nothing chosen: the whole piece sounds")
    }
}
