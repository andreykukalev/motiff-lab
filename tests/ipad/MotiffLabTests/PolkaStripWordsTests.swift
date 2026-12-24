import XCTest

@testable import MotiffLab

/// The whole-piece strip's words (kit rules, «Лист на пюпитре»; canvas PS-03; PolkaStripWords): the open strip's one
/// line in numerals (the place's bars, the cursor's position of the piece's bars) and VoiceOver's value in words: the bars on screen, the place with
/// its bar count, what sounds of it, where the cursor stands to it and the pages in view, in Russian with its plural
/// forms.
final class PolkaStripWordsTests: XCTestCase {
    private let russian = UIText(language: "ru")

    private func words(place: BarSpan? = BarSpan(10, 13), sounds: BarSpan? = nil, repeating: Bool = true,
                       cursor: PolkaStripWords.Cursor = .inside, cursorAt: BarBeat? = BarBeat(bar: 9, beat: 1),
                       inView: ClosedRange<Int>? = 1...29, piece: ClosedRange<Int>? = 1...106) -> PolkaStripWords {
        PolkaStripWords(place: place, sounds: sounds, repeating: repeating, cursor: cursor, cursorAt: cursorAt,
                        inView: inView, piece: piece, text: russian)
    }

    /// C-01, C-03: the place and its count; round, it sounds as it is.
    func off_testThePlaceIsNamedWithItsBarCount() {
        let shown = words()
        XCTAssertEqual(shown.place, PolkaStripWords.Line(name: "Место", bars: "такты 10–13 · 4 такта"))
        XCTAssertEqual(shown.sound, PolkaStripWords.Line(name: "Звучит по кругу это место"))
        XCTAssertEqual(words(place: BarSpan(12, 12)).place.bars, "такт 12 · 1 такт")
        XCTAssertEqual(words(place: BarSpan(1, 8)).place.bars, "такты 1–8 · 8 тактов")
        XCTAssertEqual(words(place: BarSpan(1, 21)).place.bars, "такты 1–21 · 21 такт")
        XCTAssertEqual(words(repeating: false).sound.name, "Звучит один раз это место")
    }

    /// F-01, E-edge-2: a place that starts or ends inside a bar goes by its address, with no count of bars it is not.
    func off_testAPlaceInsideABarHasItsBeatsAndNoCount() {
        let phrase = BarSpan(bars: 0...4, to: BarBeat(bar: 4, beat: 2), pickup: BarBeat(bar: 0, beat: 3))
        XCTAssertEqual(words(place: phrase).place.bars, "с затакта по такт 4, долю 2")
        XCTAssertEqual(words(place: phrase).line.place, "0.3–4.2")
    }

    /// C-04: with «+1 перед местом» what sounds is named apart from the place, with its own count.
    func off_testWhatSoundsWithTheBarBeforeIsNamedApart() {
        let shown = words(sounds: BarSpan(9, 13))
        XCTAssertEqual(shown.place.bars, "такты 10–13 · 4 такта", "the place unchanged")
        XCTAssertEqual(shown.sound, PolkaStripWords.Line(name: "Звучит по кругу", bars: "такты 9–13 · 5 тактов"))
        XCTAssertEqual(words(sounds: BarSpan(9, 13), repeating: false).sound.name, "Звучит один раз")
    }

    /// C-06 and the kit's words: the cursor outside what sounds, round or once.
    func off_testTheCursorOutsideWhatSoundsIsSaid() {
        XCTAssertEqual(words(cursor: .after).sound.name, "Курсор за местом, повтор ждёт")
        XCTAssertEqual(words(cursor: .before).sound.name, "Курсор до места, войдёт в повтор")
        XCTAssertEqual(words(repeating: false, cursor: .after).sound.name, "Курсор вне места, звучит от него")
        XCTAssertNil(words(sounds: BarSpan(9, 13), cursor: .before).sound.bars, "the line says where the cursor is, not the bar before")
    }

    /// E-strip-1: nothing chosen, the piece sounds from the cursor.
    func off_testWithNoPlaceThePieceSoundsFromTheCursor() {
        let shown = words(place: nil, sounds: BarSpan(9, 13), cursor: .after)
        XCTAssertEqual(shown.place, PolkaStripWords.Line(name: "Место не выбрано"))
        XCTAssertEqual(shown.sound, PolkaStripWords.Line(name: "Звучит пьеса от курсора"))
        XCTAssertNil(shown.line.place, "the open strip's line has the cursor alone")
        XCTAssertEqual(shown.line.cursor, "курсор 9.1 из 106")
        XCTAssertEqual(shown.line.spoken, "курсор: такт 9, доля 1, тактов в пьесе 106")
    }

    /// PS-03's line, in numerals with no «такт» (kit, «Такты числами»): «10–13 · курсор 9.1 из 106», from the pickup
    /// «0.3–4», the cursor in the pickup «курсор 0.3 из 106» (E-strip-5); VoiceOver has both in words. E-strip-2:
    /// before the beats are read, no cursor's position and no bars on screen.
    func off_testTheOpenStripsLineIsThePlaceAndTheCursorsPositionInNumerals() {
        let shown = words()
        XCTAssertEqual(shown.line, PolkaStripLine(name: nil, place: "10–13", cursor: "курсор 9.1 из 106", placeSpoken: "такты 10–13",
                                                  cursorSpoken: "курсор: такт 9, доля 1, тактов в пьесе 106"))
        XCTAssertEqual(shown.line.spoken, "такты 10–13, курсор: такт 9, доля 1, тактов в пьесе 106")
        XCTAssertEqual(words(place: BarSpan(12, 12)).line.place, "12.")
        XCTAssertEqual(words(place: BarSpan(0, 4, pickup: BarBeat(bar: 0, beat: 3))).line.place, "0.3–4")
        XCTAssertEqual(words(place: BarSpan(0, 4, pickup: BarBeat(bar: 0, beat: 3))).line.placeSpoken, "с затакта по такт 4")
        XCTAssertEqual(words(cursorAt: BarBeat(bar: 0, beat: 3)).line.cursor, "курсор 0.3 из 106")
        XCTAssertEqual(words(cursorAt: BarBeat(bar: 0, beat: 3)).line.cursorSpoken, "курсор: затакт, доля 3, тактов в пьесе 106")
        XCTAssertEqual(words(cursorAt: BarBeat(bar: 21, beat: 6), piece: 0...21).line.cursor, "курсор 21.6 из 21")
        XCTAssertEqual(PolkaStripWords(place: BarSpan(5, 8), sounds: nil, repeating: true, cursor: .inside, cursorAt: BarBeat(bar: 6, beat: 2),
                                       inView: nil, piece: 1...106, text: UIText(language: "en")).line.cursor,
                       "playhead 6.2 of 106", "English writes the same numerals (Andrei's answer 1 of 22.12)")
        XCTAssertEqual(shown.inView, "На экране такты 1–29 из 106")
        XCTAssertEqual(words(inView: 5...5).inView, "На экране такт 5 из 106")
        let unread = words(cursorAt: nil, inView: nil, piece: nil)
        XCTAssertNil(unread.line.cursor)
        XCTAssertNil(unread.inView)
    }

    /// The page band under the notes is gone (brief, PR 2 item 4): the pages are said with the strip, last in its value.
    func off_testVoiceOversValueEndsWithThePagesInView() {
        XCTAssertEqual(words().spoken(pages: "страница 1 из 4"),
                       "На экране такты 1–29 из 106. Место, такты 10–13 · 4 такта. Звучит по кругу это место. курсор: такт 9, доля 1, тактов в пьесе 106. страница 1 из 4")
        XCTAssertEqual(words(place: nil, cursorAt: nil, inView: nil, piece: nil).spoken(pages: ""),
                       "Место не выбрано. Звучит пьеса от курсора", "before the pages and the beats are read, neither is said")
    }

    func off_testTheCursorStandsInsideBeforeOrAfterWhatSounds() {
        XCTAssertEqual(PolkaStripWords.Cursor.of(1_000, in: 960..<1_920), .inside)
        XCTAssertEqual(PolkaStripWords.Cursor.of(480, in: 960..<1_920), .before)
        XCTAssertEqual(PolkaStripWords.Cursor.of(1_920, in: 960..<1_920), .after, "the place's end is past it")
        XCTAssertEqual(PolkaStripWords.Cursor.of(480, in: nil), .inside, "nothing chosen: the whole piece sounds")
    }
}
