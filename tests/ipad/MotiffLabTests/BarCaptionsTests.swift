import XCTest

@testable import MotiffLab

/// How a bar address is written and said (kit «Полка», «Такты числами»; Andrei, 22.12 section 3 and answer 1): on the
/// screen numerals alone, the same in Russian and in English (`barsSpan`, `barsList`, `BarBeat.text`), with no «такт»;
/// for VoiceOver words (`barsText`, `BarBeat.words`). And the piece screen's notices that name bars, each with both
/// (PolkaPlaceWords).
final class BarCaptionsTests: XCTestCase {
    private let russian = UIText(language: "ru")
    private let english = UIText(language: "en")

    func testABarIsItsNumberWithAPointAndAStretchHasNone() {
        XCTAssertEqual(barsSpan(8, 8, pickupBeat: nil), "8.")
        XCTAssertEqual(barsSpan(5, 8, pickupBeat: nil), "5–8")
        XCTAssertEqual(barsSpan(5, 8, pickupBeat: 3), "5–8", "the pickup's beat is written only from the pickup")
    }

    func testAStretchFromThePickupStartsAtItsBeat() {
        XCTAssertEqual(barsSpan(0, 4, pickupBeat: 3), "0.3–4", "«К Элизе»: the pickup is bar 0 and starts on beat 3 of 3/8")
        XCTAssertEqual(barsSpan(0, 0, pickupBeat: 3), "0.", "the pickup alone is its bar")
        XCTAssertEqual(barsSpan(0, 4, pickupBeat: nil), "0–4", "E-captions-1: its beat not known")
    }

    func testThePickupsBeatIsTheFirstBeatOfBarZero() {
        // 6/8 with a pickup of two eighths: the beats count by the metre's top number, the pickup's as in its full bar.
        let pickup = [5, 6].enumerated().map { BarBeats.Mark(at: Double($0.offset * 240), place: BarBeat(bar: 0, beat: $0.element)) }
        let first = (1...6).map { BarBeats.Mark(at: Double(480 + ($0 - 1) * 240), place: BarBeat(bar: 1, beat: $0)) }
        XCTAssertEqual(BarBeats(marks: pickup + first).pickupBeat, 5)
        XCTAssertNil(BarBeats(marks: first).pickupBeat, "a piece with no pickup")
        XCTAssertNil(BarBeats().pickupBeat, "before the beats are read")
        XCTAssertEqual(BarBeats(marks: pickup + first).at(480 + 5 * 240)?.text, "1.6", "6/8 counts 1 to 6")
    }

    /// The cases music-core's `BarText` answers alike (tests/contracts/bar-text.json, also run by BarTextTests.cs): the
    /// spans, lists and positions as written and as said, and pickups read from the playback answer, those that start
    /// between two beats too: an eighth before 4/4 is «0.4», three eighths before 3/4 «0.2».
    func testTheSharedCaseTableAnswersAsMusicCoreDoes() throws {
        struct Table: Decodable {
            struct Span: Decodable { let first: Int, last: Int, pickupBeat: Int?, screen: String, en: String, ru: String }
            struct List: Decodable { let bars: [Int], pickupBeat: Int?, screen: String }
            struct Position: Decodable { let bar: Int, beat: Int, screen: String, en: String, ru: String }
            struct Pickup: Decodable { let why: String, fromPickupToBar4: String, bars: [PlaybackAnswer.Bar], beats: [PlaybackAnswer.Beat] }
            let spans: [Span], lists: [List], positions: [Position], pickups: [Pickup]
        }
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("contracts/bar-text.json")
        let table = try JSONDecoder().decode(Table.self, from: Data(contentsOf: url))
        for span in table.spans {
            XCTAssertEqual(barsSpan(span.first, span.last, pickupBeat: span.pickupBeat), span.screen)
            XCTAssertEqual(barsText(span.first, span.last, english), span.en)
            XCTAssertEqual(barsText(span.first, span.last, russian), span.ru)
        }
        for list in table.lists {
            XCTAssertEqual(barsList(list.bars, pickupBeat: list.pickupBeat), list.screen)
        }
        for position in table.positions {
            let place = BarBeat(bar: position.bar, beat: position.beat)
            XCTAssertEqual([place.text, place.words(english), place.words(russian)], [position.screen, position.en, position.ru])
        }
        XCTAssertEqual(table.pickups.count, 3)
        for pickup in table.pickups {
            let beats = BarBeats.read(pickup.beats, bars: pickup.bars)
            XCTAssertEqual(barsSpan(0, 4, pickupBeat: beats.pickupBeat), pickup.fromPickupToBar4, pickup.why)
            XCTAssertEqual(beats.at(0)?.bar, 0, "the cursor at the start stands in the pickup: \(pickup.why)")
            XCTAssertEqual(beats.span(bars: 0...0), 0..<pickup.bars[1].onset, pickup.why)
        }
    }

    func testSeveralBarsAreAListWithNeighboursAsAStretch() {
        XCTAssertEqual(barsList([1, 3, 5, 6, 7, 8], pickupBeat: nil), "1., 3., 5–8")
        XCTAssertEqual(barsList([8], pickupBeat: nil), "8.")
        XCTAssertEqual(barsList([8, 7], pickupBeat: nil), "7–8")
        XCTAssertEqual(barsList([0, 1, 4], pickupBeat: 3), "0.3–1, 4.")
        XCTAssertEqual(barsList([], pickupBeat: nil), "")
    }

    func testAPositionIsBarAndBeatAndVoiceOverHasItInWords() {
        let place = BarBeat(bar: 6, beat: 2)
        XCTAssertEqual(place.text, "6.2")
        XCTAssertEqual(place.words(russian), "такт 6, доля 2")
        XCTAssertEqual(place.words(english), "bar 6, beat 2", "Andrei's answer 1 of 22.12")
        XCTAssertEqual(BarBeat(bar: 0, beat: 3).words(russian), "затакт, доля 3")
    }

    func testVoiceOverKeepsTheWord() {
        XCTAssertEqual(barsText(9, 12, russian), "такты 9–12")
        XCTAssertEqual(barsText(9, 9, english), "bar 9")
    }

    func testANewPlaceIsToldInNumeralsAndSaidInWords() {
        let words = PolkaPlaceWords(text: russian, pickupBeat: 3)
        let plain = words.newPlace(12, 12, lead: nil, playing: false)
        XCTAssertEqual(plain.text, "Место: 12.", "C-03")
        XCTAssertEqual(plain.detail, "Курсор в его начале.")
        XCTAssertEqual(plain.spoken, "Место: такт 12. Курсор в его начале.")
        XCTAssertTrue(plain.bringsBack)
        let led = words.newPlace(5, 8, lead: 4, playing: true)
        XCTAssertEqual(led.text, "Место: 5–8")
        XCTAssertEqual(led.detail, "Звучит: 4–8. Курсор в начале, игра продолжается отсюда.", "behaviour 4.4.3: «Место: 5–8», «Звучит: 4–8»")
        XCTAssertEqual(led.spoken, "Место: такты 5–8. Звучит: такты 4–8. Курсор в начале, игра продолжается отсюда.")
        XCTAssertEqual(words.newPlace(0, 4, lead: nil, playing: false).text, "Место: 0.3–4")
        XCTAssertEqual(PolkaPlaceWords(text: english, pickupBeat: nil).newPlace(5, 8, lead: nil, playing: false).text, "Place: 5–8")
    }

    func testAPlaceClearedAndABarAddedAreToldInNumerals() {
        let words = PolkaPlaceWords(text: russian, pickupBeat: nil)
        XCTAssertEqual(words.cleared(10, 13).text, "Снято: 10–13")
        XCTAssertEqual(words.cleared(10, 13).spoken, "Снято: такты 10–13")
        let added = words.added(15, from: 10)
        XCTAssertEqual(added.text, "Добавлен 15.", "C-05")
        XCTAssertEqual(added.backTitle, "Убрать 15.")
        XCTAssertEqual(added.detail, "Место: 10–15")
        XCTAssertEqual(added.spoken, "Добавлен такт 15. Место: такты 10–15")
        XCTAssertEqual(added.backSpoken, "Убрать такт 15")
        let inEnglish = PolkaPlaceWords(text: english, pickupBeat: nil).added(15, from: 10)
        XCTAssertEqual([inEnglish.text, inEnglish.backTitle, inEnglish.spoken], ["Added 15.", "Remove 15.", "Added bar 15. Place: bars 10–15"])
    }

    /// A panel's row of the place (review of #1084): VoiceOver hears the bars in words wherever the row writes numerals,
    /// beside an own phrase's name and where the bars are the name.
    func testAPanelsPlaceIsSaidInWords() {
        let words = PolkaPlaceWords(text: russian, pickupBeat: 3)
        let own = PolkaPanelPlace(PlaceName(name: "Фраза 2", bars: words.bars(5, 8), own: true), spokenBars: words.spoken(5, 8))
        XCTAssertEqual(own.bars, "5–8")
        XCTAssertEqual(own.said, "Фраза 2, такты 5–8")
        let other = PolkaPanelPlace(PlaceName(name: words.bars(10, 13), bars: "", own: false), spokenBars: words.spoken(10, 13))
        XCTAssertEqual(other.name, "10–13")
        XCTAssertEqual(other.said, "такты 10–13")
        let listed = PolkaPanelPlace(name: "9 фраз", handwritten: false, bars: words.bars(0, 39), barsSpoken: words.spoken(0, 39), swatch: false)
        XCTAssertEqual(listed.bars, "0.3–39")
        XCTAssertEqual(listed.said, "9 фраз, с затакта по такт 39")
    }

    /// What stage 3 writes of bars (reviews of #1080 and #1081): the bars a rhythm figure goes by, a sign's bar and the
    /// signs' title are numerals; VoiceOver has the title in words.
    func testAFiguresBarsASignsBarAndTheSignsTitleAreNumerals() {
        XCTAssertEqual(barsList([1, 3, 5, 6, 7, 8], pickupBeat: nil), "1., 3., 5–8")
        let beats = BarBeats(marks: (0...9).map { BarBeats.Mark(at: Double($0 * 1920), place: BarBeat(bar: $0 + 1, beat: 1)) })
        let sign = Understanding.Sign(kind: "sharp", text: "Диез: на полтона выше", place: "такт 9", tick: 8 * 1920)
        XCTAssertEqual(PolkaSignWords.place(sign, beats: beats), "9.")
        var everyLine = sign
        everyLine.tick = nil
        everyLine.place = "в начале каждой строки"
        XCTAssertEqual(PolkaSignWords.place(everyLine, beats: beats), "в начале каждой строки", "in no one bar: music-core's words")
        XCTAssertEqual(PolkaSignWords.place(sign, beats: BarBeats()), "такт 9", "before the beats are read")
        let words = PolkaPlaceWords(text: russian, pickupBeat: nil)
        XCTAssertEqual(PolkaSignWords.title((1, 8), words: words).shown, "Знаки в 1–8")
        XCTAssertEqual(PolkaSignWords.title((1, 8), words: words).spoken, "Знаки, такты 1–8")
        XCTAssertEqual(PolkaSignWords.title(nil, words: words).shown, "Знаки")
    }

    /// The place panel's two rows and the shelf's chip (kit, «Такты числами»; canvas PS-04, C-04, C-05).
    func testThePlacePanelsRowsHaveNoBarWordOnTheScreen() {
        XCTAssertEqual(russian["polkaPiece.leadBar"], "+1 перед местом")
        XCTAssertEqual(russian["polkaPiece.leadBar.mark"], "+1 перед местом", "written over the bar in the notes")
        XCTAssertEqual(russian["polkaPiece.addBar"], "+1 после места")
        XCTAssertEqual(russian.format("polkaPiece.addBar.becomes", barsSpan(5, 9, pickupBeat: nil)), "место станет 5–9")
        XCTAssertEqual(russian.format("polkaPiece.addBar.upTo", barsSpan(9, 9, pickupBeat: nil)), "До 9.", "PS-04")
        // VoiceOver's names are the words on the screen (kit; Voice Control says what it sees): the bars are in the hints.
        XCTAssertEqual(russian.format("polkaPiece.leadBar.hint", PolkaPlaceWords(text: russian, pickupBeat: nil).spokenFrom(9)), "Звучит с такта 9, место не меняется")
        XCTAssertEqual(russian.format("polkaPiece.addBar.hint", "5", "9"), "Место станет тактами 5–9")
        XCTAssertEqual(english["polkaPiece.leadBar"], "+1 before the place")
        XCTAssertEqual(english["polkaPiece.addBar"], "+1 after the place")
    }
}
