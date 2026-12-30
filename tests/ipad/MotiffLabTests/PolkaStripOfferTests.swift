import XCTest

@testable import MotiffLab

/// The one action of the open strip (PolkaStripOffer; Andrei's answer 6 of 23.12; canvas PS-07) and the
/// line «Место не выбрано» offers to choose (`PolkaPlaceAtCursor.line`), with their words.
final class PolkaStripOfferTests: XCTestCase {
    private let russian = UIText.of("ru")
    private let english = UIText.of("en")

    private func cue() throws -> PolkaPhraseCue {
        let phrases = try XCTUnwrap(PiecePhrases(answer: KitPiece.phrasesAnswer(ends: [7680, 15360])))
        return .choose(PhrasePlace(unit: try XCTUnwrap(phrases.units.last)))
    }

    private func offer(_ strip: PolkaStripOpening?, noPlace: PolkaPlaceAtCursor.Found? = nil, bringsBack: Bool = false,
                       cue: PolkaPhraseCue? = nil) -> PolkaStripOffer? {
        PolkaStripOffer.of(strip: strip, noPlace: noPlace, bringsBack: bringsBack, cue: cue)
    }

    func testAfterTheStartItOffersTheWayBack() throws {
        XCTAssertEqual(offer(.touched, bringsBack: true, cue: try cue()), .bringBack)
    }

    func testAtAnyOtherTimeThePhrasesOffer() throws {
        let cue = try cue()
        XCTAssertEqual(offer(.touched, cue: cue), .phrase(cue))
        XCTAssertNil(offer(.touched))
    }

    func testNoPlaceOffersWhatTheCursorStandsInOrNothing() throws {
        let line = PolkaPlaceAtCursor.Place.line(15_360..<32_640)
        XCTAssertEqual(offer(.held(.noPlace), noPlace: .place(line), bringsBack: true), .place(line))
        let cue = try cue()
        XCTAssertNil(offer(.held(.noPlace), noPlace: .reading, cue: cue))
        XCTAssertNil(offer(.held(.noPlace), noPlace: .nothing), "a PDF with no notes: the words say how to choose")
    }

    /// E-phrase-open-7: told as the app opens the strip, never for one the musician opened.
    func testVoiceOverIsToldWhatTheAppOpenedTheStripFor() {
        func told(_ strip: PolkaStripOpening?, noPlace: PolkaPlaceAtCursor.Found? = nil, action: String? = "Кнопка") -> String? {
            PolkaStripOffer.told(strip: strip, noPlace: noPlace, line: "Строка", action: action)
        }
        XCTAssertNil(told(.held(.noPlace), noPlace: .reading), "not before the button is known")
        XCTAssertEqual(told(.held(.noPlace), noPlace: .place(.line(0..<1920))), "Строка. Кнопка")
        XCTAssertEqual(told(.held(.noPlace), noPlace: .nothing, action: nil), "Строка", "how to choose, in the line")
        XCTAssertNil(told(.touched, noPlace: .nothing))
        XCTAssertNil(told(nil, noPlace: .nothing))
    }

    func testTheWordsAreTheCanvassInBothLanguages() {
        XCTAssertEqual(russian["polkaPiece.begin.goOn"], "продолжить")
        XCTAssertEqual(russian["polkaPiece.begin.start"], "С начала")
        XCTAssertEqual(russian["polkaPiece.fromStart"], "С начала пьесы")
        XCTAssertEqual(english["polkaPiece.fromStart"], "From the start of the piece")
        XCTAssertEqual(russian.format("polkaPiece.chooseLine", "9–17"), "Выбрать строку 9–17")
        XCTAssertEqual(english.format("polkaPiece.chooseLine", "9–17"), "Choose line 9–17")
        XCTAssertEqual(russian.format("polkaPiece.chooseLine.spoken", "такты 9–17"), "Выбрать строку, где курсор: такты 9–17")
        for text in [russian, english] {
            XCTAssertEqual(text["polkaPiece.continueFrom"], "polkaPiece.continueFrom", "«Продолжить с фразы N» is gone")
        }
    }

    // MARK: - The line with the cursor

    /// Bars of four quarters from bar `first`, the first only its last beat where it is 0, a pickup.
    private func beats(_ bars: ClosedRange<Int>) -> BarBeats {
        var at = 0.0
        var marks: [BarBeats.Mark] = []
        for bar in bars {
            for beat in (bar == 0 ? 4 : 1)...4 {
                marks.append(BarBeats.Mark(at: at, place: BarBeat(bar: bar, beat: beat)))
                at += 480
            }
        }
        return BarBeats(marks: marks)
    }

    /// The bars as the page drew them, `line` telling the system of each by its number.
    private func drawn(_ beats: BarBeats, line: (Int) -> Int) -> [PolkaPieceBarFrame] {
        beats.bars.map { PolkaPieceBarFrame(tick: $0.start, line: line($0.number), frame: .zero) }
    }

    private func words(_ ticks: Range<Double>?, _ beats: BarBeats) -> String? {
        ticks.flatMap { beats.address(of: $0)?.text }
    }

    func testTheLineIsTheSystemWithTheCursorAsTheScreenHasIt() {
        let beats = beats(1...30)
        let cursor = beats.bars[10].start + 480
        let nine = drawn(beats) { ($0 - 1) / 9 }
        XCTAssertEqual(words(PolkaPlaceAtCursor.line(at: cursor, bars: nine, beats: beats), beats), "10–18")
        let four = drawn(beats) { ($0 - 1) / 4 }
        XCTAssertEqual(words(PolkaPlaceAtCursor.line(at: cursor, bars: four, beats: beats), beats), "9–12", "larger notes, other systems")
        XCTAssertEqual(words(PolkaPlaceAtCursor.line(at: beats.bars[29].start, bars: nine, beats: beats), beats), "28–30", "to the piece's end")
        XCTAssertNil(PolkaPlaceAtCursor.line(at: cursor, bars: [], beats: beats), "no bars on the page, as a PDF with no notes")
        XCTAssertNil(PolkaPlaceAtCursor.line(at: 0, bars: nine, beats: BarBeats()), "nor before the beats are read")
    }

    func testAFirstLineStartsWithItsPickup() {
        let beats = beats(0...12)
        let line = PolkaPlaceAtCursor.line(at: 480, bars: drawn(beats) { $0 / 7 }, beats: beats)
        XCTAssertEqual(line?.lowerBound, 0)
        XCTAssertEqual(words(line, beats), "0.4–6")
    }

    func testALineLongerThanAPlaceMayBeGivesThirtyTwoBarsFromTheCursors() {
        let beats = beats(1...50)
        let one = drawn(beats) { _ in 0 }
        XCTAssertEqual(words(PolkaPlaceAtCursor.line(at: beats.bars[4].start + 960, bars: one, beats: beats), beats), "5–36")
        XCTAssertEqual(words(PolkaPlaceAtCursor.line(at: beats.bars[39].start, bars: one, beats: beats), beats), "40–50", "no further than the line")
    }
}
