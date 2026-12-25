import XCTest

@testable import MotiffLab

/// How a bar address is written and said (kit «Полка», «Такты числами»; Andrei, 22.12 section 3 and answer 1): on the
/// screen numerals alone, the same in Russian and in English (`BarSpan.text`, `barsList`, `BarBeat.text`), with no «такт»;
/// for VoiceOver words (`BarSpan.words`, `BarBeat.words`). And the piece screen's notices that name bars, each with both
/// (PolkaPlaceWords).
final class BarCaptionsTests: XCTestCase {
    private let russian = UIText(language: "ru")
    private let english = UIText(language: "en")
    /// «К Элизе»: an eighth before 3/8.
    private let elisePickup = BarBeat(bar: 0, beat: 3)

    func testABarIsItsNumberWithAPointAndAStretchHasNone() {
        XCTAssertEqual(barsSpan(8, 8, pickupBeat: nil), "8.")
        XCTAssertEqual(barsSpan(5, 8, pickupBeat: nil), "5–8")
        XCTAssertEqual(barsSpan(5, 8, pickupBeat: elisePickup), "5–8", "the pickup's beat is written only from the pickup")
    }

    func testAStretchFromThePickupStartsAtItsBeat() {
        XCTAssertEqual(barsSpan(0, 4, pickupBeat: elisePickup), "0.3–4", "«К Элизе»: the pickup is bar 0 and starts on beat 3 of 3/8")
        XCTAssertEqual(barsSpan(0, 0, pickupBeat: elisePickup), "0.", "the pickup alone is its bar")
        XCTAssertEqual(barsSpan(0, 4, pickupBeat: nil), "0–4", "E-captions-1: its beat not known")
    }

    func testThePickupsBeatIsTheFirstBeatOfBarZero() {
        // 6/8 with a pickup of two eighths: the beats count by the metre's top number, the pickup's as in its full bar.
        let pickup = [5, 6].enumerated().map { BarBeats.Mark(at: Double($0.offset * 240), place: BarBeat(bar: 0, beat: $0.element)) }
        let first = (1...6).map { BarBeats.Mark(at: Double(480 + ($0 - 1) * 240), place: BarBeat(bar: 1, beat: $0)) }
        XCTAssertEqual(BarBeats(marks: pickup + first).pickupBeat, BarBeat(bar: 0, beat: 5))
        XCTAssertNil(BarBeats(marks: first).pickupBeat, "a piece with no pickup")
        XCTAssertNil(BarBeats().pickupBeat, "before the beats are read")
        XCTAssertEqual(BarBeats(marks: pickup + first).at(480 + 5 * 240)?.text, "1.6", "6/8 counts 1 to 6")
    }

    /// The cases music-core's `BarText` answers alike (tests/contracts/bar-text.json, also run by BarTextTests.cs): the
    /// spans, lists and positions as written and as said, the parts of a beat, places that start and end inside a bar with
    /// their way back to the time they name, and pickups read from the playback answer, those that start between two beats
    /// too: an eighth before 4/4 is «0.4½», three eighths before 3/4 «0.2½».
    func testTheSharedCaseTableAnswersAsMusicCoreDoes() throws {
        struct Table: Decodable {
            struct Span: Decodable { let first: Int, last: Int, pickupBeat: Int?, screen: String, en: String, ru: String }
            struct List: Decodable { let bars: [Int], pickupBeat: Int?, screen: String }
            struct Position: Decodable { let bar: Int, beat: Int, screen: String, en: String, ru: String }
            struct Pickup: Decodable { let why: String, fromPickupToBar4: String, bars: [PlaybackAnswer.Bar], beats: [PlaybackAnswer.Beat] }
            struct Fraction: Decodable { let of: [Double], sign: String, en: String, ru: String }
            struct Stretch: Decodable { let onset: Double, end: Double, screen: String, en: String, ru: String, rounded: Bool? }
            struct Places: Decodable { let why: String, meter: [Double], pickupTicks: Double, end: Double, stretches: [Stretch] }
            let spans: [Span], lists: [List], positions: [Position], fractions: [Fraction], places: [Places], pickups: [Pickup]
        }
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("contracts/bar-text.json")
        let table = try JSONDecoder().decode(Table.self, from: Data(contentsOf: url))
        func pickup(_ beat: Int?) -> BarBeat? { beat.map { BarBeat(bar: 0, beat: $0) } }
        for span in table.spans {
            XCTAssertEqual(barsSpan(span.first, span.last, pickupBeat: pickup(span.pickupBeat)), span.screen)
            XCTAssertEqual(barsText(span.first, span.last, english), span.en)
            XCTAssertEqual(barsText(span.first, span.last, russian), span.ru)
        }
        for list in table.lists {
            XCTAssertEqual(barsList(list.bars, pickupBeat: pickup(list.pickupBeat)), list.screen)
        }
        for position in table.positions {
            let place = BarBeat(bar: position.bar, beat: position.beat)
            XCTAssertEqual([place.text, place.words(english), place.words(russian)], [position.screen, position.en, position.ru])
        }
        XCTAssertEqual(table.fractions.map(\.sign), BeatPart.allCases.map(\.sign))
        for fraction in table.fractions {
            let part = try XCTUnwrap(BeatPart(sign: fraction.sign))
            XCTAssertEqual(BeatPart.passed(480 * fraction.of[0] / fraction.of[1], of: 480), part, fraction.sign)
            XCTAssertEqual([part.words(english), part.words(russian)], [fraction.en, fraction.ru])
        }
        for places in table.places {
            let beats = Self.beats(meter: places.meter, pickup: places.pickupTicks, end: places.end)
            for stretch in places.stretches {
                let address = try XCTUnwrap(beats.address(of: stretch.onset..<stretch.end), stretch.screen)
                XCTAssertEqual([address.text, address.words(english), address.words(russian)], [stretch.screen, stretch.en, stretch.ru], places.why)
                guard stretch.rounded != true else { continue }
                XCTAssertEqual(beats.ticks(of: address), stretch.onset..<stretch.end, "the way back from \(stretch.screen): \(places.why)")
            }
        }
        XCTAssertEqual(table.pickups.count, 3)
        for pickup in table.pickups {
            let beats = BarBeats.read(pickup.beats, bars: pickup.bars, end: pickup.bars[1].onset + pickup.bars[1].beatTicks * pickup.bars[1].beatsPerBar)
            XCTAssertEqual(barsSpan(0, 4, pickupBeat: beats.pickupBeat), pickup.fromPickupToBar4, pickup.why)
            XCTAssertEqual(beats.at(0)?.bar, 0, "the cursor at the start stands in the pickup: \(pickup.why)")
            XCTAssertEqual(beats.span(bars: 0...0), 0..<pickup.bars[1].onset, pickup.why)
        }
    }

    /// A piece of one `meter` (its top number and its bottom one) with a `pickup` of that many ticks, as music-core's
    /// playback answer tells it: a beat every denominator's value.
    private static func beats(meter: [Double], pickup: Double, end: Double) -> BarBeats {
        let beat = 1920 / meter[1], full = beat * meter[0]
        var bars: [PlaybackAnswer.Bar] = [], marks: [PlaybackAnswer.Beat] = []
        var start = pickup > 0 ? pickup - full : 0, number = pickup > 0 ? 0 : 1
        while start < end {
            // The pickup holds only the beats of its full bar from the piece's start on.
            let missing = max(0, -start / beat)
            bars.append(.init(number: number, onset: max(0, start), beatTicks: beat, beatsPerBar: meter[0], firstBeat: Int(missing) + 1, origin: start,
                              countTicks: beat))
            for index in Int(missing.rounded(.up))..<Int(meter[0]) where start + Double(index) * beat < end {
                marks.append(.init(at: start + Double(index) * beat, downbeat: index == 0, bar: number, beat: index + 1))
            }
            start += full
            number += 1
        }
        return BarBeats.read(marks, bars: bars, end: end)
    }

    /// A bar printed longer than its meter is one bar, whole, whose beats go on past the meter's (#1346).
    func testABarLongerThanItsMeterIsOneBar() {
        let bars = [(1, 0.0), (2, 2880.0)].map { number, onset in
            PlaybackAnswer.Bar(number: number, onset: onset, beatTicks: 480, beatsPerBar: 4, firstBeat: 1, origin: onset, countTicks: 480)
        }
        let marks = (0..<10).map { index in
            PlaybackAnswer.Beat(at: Double(index) * 480, downbeat: index == 0 || index == 6, bar: index < 6 ? 1 : 2, beat: index < 6 ? index + 1 : index - 5)
        }
        let beats = BarBeats.read(marks, bars: bars, end: 4800)
        XCTAssertEqual(beats.span(bars: 1...1), 0..<2880)
        XCTAssertEqual(beats.address(of: 0..<2880)?.text, "1.")
        XCTAssertEqual(beats.address(of: 1920..<2880)?.text, "1.5–1.6")
    }

    /// An address that names bars the piece has not is cut to what it has.
    func testAnAddressPastThePieceIsCutToIt() {
        let beats = Self.beats(meter: [3, 8], pickup: 240, end: 16800)
        XCTAssertEqual(beats.ticks(of: BarSpan(20, 40)), 13920..<16800)
        XCTAssertNil(beats.ticks(of: BarSpan(40, 44)))
        XCTAssertNil(BarBeats().ticks(of: BarSpan(1, 4)), "before the beats are read")
        XCTAssertEqual(BarBeats().address(of: 0..<2880, bars: 0...4), BarSpan(0, 4), "its bars alone until then")
    }

    /// VoiceOver on the notes (E-edge-7): the pickup is «затакт», never «такт 0», and a phrase's or a part's boundary is said
    /// with its beat, by the rule of a place's end.
    func testTheBarsAndTheBoundariesOnTheNotesAreSaidByTheirAddress() {
        let beats = Self.beats(meter: [3, 8], pickup: 240, end: 16800)
        func bar(_ number: Int) -> PolkaPieceNotes.SpokenBar { .init(id: 0, number: number, frame: .zero) }
        XCTAssertEqual([bar(0).words(russian), bar(0).words(english)], ["затакт", "pickup"])
        XCTAssertEqual([bar(5).words(russian), bar(5).words(english)], ["такт 5", "bar 5"])
        func boundary(_ at: Double, after bar: Int, part: Bool = false) -> PolkaPieceNotes.SpokenBoundary {
            .init(id: at, part: part, after: bar, frame: .zero)
        }
        XCTAssertEqual(boundary(2880, after: 4).words(in: beats, russian), "Граница фразы после такта 4, доли 2")
        XCTAssertEqual(boundary(2880, after: 4).words(in: beats, english), "Phrase boundary after bar 4, beat 2")
        XCTAssertEqual(boundary(2760, after: 4, part: true).words(in: beats, russian), "Граница части после такта 4, доли 2 с половиной")
        XCTAssertEqual(boundary(3120, after: 4).words(in: beats, russian), "Граница фразы после такта 4", "at the bar's end the bar alone")
        XCTAssertEqual(boundary(960, after: 1, part: true).words(in: beats, english), "Part boundary after bar 1")
        XCTAssertEqual(boundary(240, after: 0).words(in: beats, russian), "Граница фразы после затакта")
        XCTAssertEqual(boundary(240, after: 0).words(in: beats, english), "Phrase boundary after the pickup")
        XCTAssertEqual(boundary(2880, after: 4).words(in: BarBeats(), russian), "Граница фразы после такта 4", "before the beats are read")
    }

    func testSeveralBarsAreAListWithNeighboursAsAStretch() {
        XCTAssertEqual(barsList([1, 3, 5, 6, 7, 8], pickupBeat: nil), "1., 3., 5–8")
        XCTAssertEqual(barsList([8], pickupBeat: nil), "8.")
        XCTAssertEqual(barsList([8, 7], pickupBeat: nil), "7–8")
        XCTAssertEqual(barsList([0, 1, 4], pickupBeat: elisePickup), "0.3–1, 4.")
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
        let words = PolkaPlaceWords(text: russian)
        let plain = words.newPlace(BarSpan(12, 12), sounds: nil, playing: false)
        XCTAssertEqual(plain.text, "Место: 12.", "C-03")
        XCTAssertEqual(plain.detail, "Курсор в его начале.")
        XCTAssertEqual(plain.spoken, "Место: такт 12. Курсор в его начале.")
        XCTAssertTrue(plain.bringsBack)
        let led = words.newPlace(BarSpan(5, 8), sounds: BarSpan(4, 8), playing: true)
        XCTAssertEqual(led.text, "Место: 5–8")
        XCTAssertEqual(led.detail, "Звучит: 4–8. Курсор в начале, игра продолжается отсюда.", "behaviour 4.4.3: «Место: 5–8», «Звучит: 4–8»")
        XCTAssertEqual(led.spoken, "Место: такты 5–8. Звучит: такты 4–8. Курсор в начале, игра продолжается отсюда.")
        let phrase = BarSpan(bars: 0...4, to: BarBeat(bar: 4, beat: 2), pickup: elisePickup)
        XCTAssertEqual(words.newPlace(phrase, sounds: nil, playing: false).text, "Место: 0.3–4.2", "F-01")
        XCTAssertEqual(words.newPlace(phrase, sounds: nil, playing: false).spoken, "Место: с затакта по такт 4, долю 2. Курсор в его начале.")
        XCTAssertEqual(PolkaPlaceWords(text: english).newPlace(BarSpan(5, 8), sounds: nil, playing: false).text, "Place: 5–8")
    }

    func testAPlaceClearedAndABarAddedAreToldInNumerals() {
        let words = PolkaPlaceWords(text: russian)
        XCTAssertEqual(words.cleared(BarSpan(10, 13)).text, "Снято: 10–13")
        XCTAssertEqual(words.cleared(BarSpan(10, 13)).spoken, "Снято: такты 10–13")
        let added = words.added(15, place: BarSpan(10, 15))
        XCTAssertEqual(added.text, "Добавлен 15.", "C-05")
        XCTAssertEqual(added.backTitle, "Убрать 15.")
        XCTAssertEqual(added.detail, "Место: 10–15")
        XCTAssertEqual(added.spoken, "Добавлен такт 15. Место: такты 10–15")
        XCTAssertEqual(added.backSpoken, "Убрать такт 15")
        let inEnglish = PolkaPlaceWords(text: english).added(15, place: BarSpan(10, 15))
        XCTAssertEqual([inEnglish.text, inEnglish.backTitle, inEnglish.spoken], ["Added 15.", "Remove 15.", "Added bar 15. Place: bars 10–15"])
    }

    /// A panel's row of the place (review of #1084): VoiceOver hears the bars in words wherever the row writes numerals,
    /// beside an own phrase's name and where the bars are the name.
    func testAPanelsPlaceIsSaidInWords() {
        func row(_ address: BarSpan, name: String?) -> PolkaPanelPlace {
            PolkaPanelPlace(PlaceName(name: name ?? address.text, bars: name == nil ? "" : address.text, own: name != nil), spokenBars: address.words(russian))
        }
        let own = row(BarSpan(bars: 4...8, from: BarBeat(bar: 4, beat: 3)), name: "Фраза 2")
        XCTAssertEqual(own.bars, "4.3–8", "F-01")
        XCTAssertEqual(own.said, "Фраза 2, с такта 4, доли 3, по такт 8")
        let other = row(BarSpan(10, 13), name: nil)
        XCTAssertEqual(other.name, "10–13")
        XCTAssertEqual(other.said, "такты 10–13")
        let all = BarSpan(0, 39, pickup: elisePickup)
        let listed = PolkaPanelPlace(name: "9 фраз", handwritten: false, bars: all.text, barsSpoken: all.words(russian), swatch: false)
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
        XCTAssertEqual(PolkaSignWords.title(BarSpan(1, 8), russian).shown, "Знаки в 1–8")
        XCTAssertEqual(PolkaSignWords.title(BarSpan(1, 8), russian).spoken, "Знаки, такты 1–8")
        XCTAssertEqual(PolkaSignWords.title(nil, russian).shown, "Знаки")
    }

    /// The place panel's two rows and the shelf's chip (kit, «Такты числами»; canvas PS-04, C-04, C-05).
    func testThePlacePanelsRowsHaveNoBarWordOnTheScreen() {
        XCTAssertEqual(russian["polkaPiece.leadBar"], "+1 перед местом")
        XCTAssertEqual(russian["polkaPiece.leadBar.mark"], "+1 перед местом", "written over the bar in the notes")
        XCTAssertEqual(russian["polkaPiece.addBar"], "+1 после места")
        XCTAssertEqual(russian.format("polkaPiece.addBar.becomes", barsSpan(5, 9, pickupBeat: nil)), "место станет 5–9")
        XCTAssertEqual(russian.format("polkaPiece.addBar.upTo", barsSpan(9, 9, pickupBeat: nil)), "До 9.", "PS-04")
        // VoiceOver's names are the words on the screen (kit; Voice Control says what it sees): the bars are in the hints.
        XCTAssertEqual(russian.format("polkaPiece.leadBar.hint", PolkaPlaceWords(text: russian).spokenFrom(9)), "Звучит с такта 9, место не меняется")
        XCTAssertEqual(russian.format("polkaPiece.addBar.hint", "5", "9"), "Место станет тактами 5–9")
        XCTAssertEqual(english["polkaPiece.leadBar"], "+1 before the place")
        XCTAssertEqual(english["polkaPiece.addBar"], "+1 after the place")
    }
}
