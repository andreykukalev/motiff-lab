import SwiftUI
import XCTest

@testable import MotiffLab

/// How «Записать себя» lists a place's takes (Andrei's answer 1 of 22.12; kit rules 108, «Записи себя»; canvas O-03):
/// the place's own takes first, then under «Внутри фразы 2» those of the stretches inside it, each captioned with its
/// stretch, «Часть 2а» or «5–6»; the newest first in each group; a take keeps the stretch it was played at when the
/// musician moves a phrase's boundary.
final class PolkaTakeGroupsTests: XCTestCase {
    /// A bar of four quarters, in ticks.
    private let bar = 1920
    private let russian = UIText.of("ru")
    /// Twelve bars from bar 1, each told by its first beat.
    private lazy var beats = BarBeats(marks: (1...12).map { BarBeats.Mark(at: Double(($0 - 1) * bar), place: BarBeat(bar: $0, beat: 1)) })

    /// Phrase 2 over the bars `first`–`last`, cut in the parts а and б after the bar `cut`.
    private func phrases(_ first: Int = 5, _ last: Int = 8, cut: Int = 6) throws -> PiecePhrases {
        func span(_ from: Int, _ to: Int) -> String {
            #""onset": \#((from - 1) * bar), "end": \#(to * bar), "selectable": {"onset": \#((from - 1) * bar), "end": \#(to * bar)}"#
        }
        let parts = #"{"index": 0, "letter": "а", "name": null, \#(span(first, cut))}, {"index": 1, "letter": "б", "name": null, \#(span(cut + 1, last))}"#
        let phrase = #"{"number": 2, "name": null, \#(span(first, last)), "firstBar": \#(first), "lastBar": \#(last), "bar": \#(first), "beat": 1, "parts": [\#(parts)], "splitLetters": ["а", "б", "в"]}"#
        let state = #"{"spans": [], "cuts": [], "names": [], "partNames": [], "remembered": null}"#
        return try XCTUnwrap(PiecePhrases(answer: #"{"phrases": [\#(phrase)], "remembered": null, "state": \#(state), "sections": []}"#))
    }

    /// A take of the bars `first`–`last`, recorded on the `day` of December.
    private func take(_ id: String, _ first: Int, _ last: Int, day: Int) -> Take {
        Take(id: id, onset: (first - 1) * bar, end: last * bar, recorded: Date(timeIntervalSince1970: Double(day) * 86_400), milliseconds: 6000)
    }

    func testThePlacesOwnTakesComeFirstThenThoseInsideItEachNewestFirst() {
        // As the store reads them: the newest first.
        let listed = [take("part-new", 5, 6, day: 22), take("own-new", 5, 8, day: 21), take("bars", 6, 7, day: 20),
                      take("own-old", 5, 8, day: 19), take("part-old", 7, 8, day: 18)]
        let phrase = PolkaTakes.groups(of: listed, at: 4 * bar..<8 * bar)
        XCTAssertEqual(phrase.own.map(\.id), ["own-new", "own-old"])
        XCTAssertEqual(phrase.inside.map(\.id), ["part-new", "bars", "part-old"])
        XCTAssertEqual(PolkaTakes.newAndPrevious(of: listed, at: 4 * bar..<8 * bar)?.map(\.id), ["own-new", "own-old"],
                       "in a row only takes of the same stretch")

        let part = PolkaTakes.groups(of: [take("part-new", 5, 6, day: 22)], at: 4 * bar..<6 * bar)
        XCTAssertEqual(part.own.map(\.id), ["part-new"], "at the part its take is its own")
        XCTAssertEqual(part.inside, [])
        XCTAssertEqual(PolkaTakes.groups(of: listed, at: nil).own, [], "no place")
    }

    /// Brief of 30 December, part 10: with no place a take goes from the cursor to «Стоп»; it is of no place, and with none chosen every take shows.
    func testATakeWithNoPlaceShowsWithNoneChosen() throws {
        let from = Take(id: "from", onset: 5 * bar, end: 5 * bar, recorded: Date(), milliseconds: 6000)
        let pages = Take(id: "pages", onset: 0, end: 0, recorded: Date(), milliseconds: 6000, page: 3)
        let listed = [from, pages, take("own", 5, 8, day: 21)]
        XCTAssertEqual(PolkaTakes.shown(listed, at: 0..<12 * bar).map(\.id), ["own"])
        XCTAssertEqual(PolkaTakes.shown(listed, at: nil), listed)
        XCTAssertEqual(PolkaTakes.groups(of: listed, at: nil).inside, listed)
        let shown = try XCTUnwrap(PolkaTakes.stretch(of: from, phrases: nil, beats: beats, russian))
        XCTAssertEqual([shown.shown, shown.spoken], ["с 6.", "с такта 6"])
        XCTAssertEqual(PolkaTakes.stretch(of: pages, phrases: nil, beats: beats, russian)?.shown, "стр. 3")
        XCTAssertEqual(PolkaTakes.atCursor(bar: 6, russian).shown, "с 6., где курсор")
        XCTAssertEqual(PolkaTakes.atCursor(bar: 0, russian).shown, "с затакта, где курсор")
    }

    /// The phrase «Выбрать фразу N» offers with no place (PolkaPlaceAtCursor): the one that holds the cursor,
    /// whole also where it is divided; a boundary belongs to the phrase it opens; in the unmarked rest none.
    func testThePhraseAtTheCursorIsTheWholeOneThatHoldsIt() throws {
        let phrases = try phrases()
        let inside = try XCTUnwrap(phrases.whole(at: Double(6 * bar + 480)), "bar 7, in part б")
        XCTAssertEqual(inside.number, "2", "the phrase, not its part")
        XCTAssertNil(inside.part)
        XCTAssertEqual(phrases.whole(at: Double(6 * bar))?.number, "2", "on the boundary of its parts")
        XCTAssertNil(phrases.whole(at: Double(8 * bar)), "on the last boundary the unmarked rest begins")
        XCTAssertNil(phrases.whole(at: Double(10 * bar)), "in the unmarked rest")

        let two = try XCTUnwrap(PiecePhrases(answer: KitPiece.phrasesAnswer(ends: [4 * bar, 8 * bar])))
        XCTAssertEqual(two.whole(at: 0)?.number, "1")
        XCTAssertEqual(two.whole(at: Double(4 * bar - 1))?.number, "1", "just before the boundary")
        XCTAssertEqual(two.whole(at: Double(4 * bar))?.number, "2", "on it: the phrase that begins there")
    }

    func testATakeInsideThePlaceIsCaptionedWithItsPartOrItsBars() throws {
        let phrases = try phrases()
        let part = try XCTUnwrap(PolkaTakes.stretch(of: take("a", 5, 6, day: 20), phrases: phrases, beats: beats, russian))
        XCTAssertEqual(part.shown, "Часть 2а")
        XCTAssertEqual(part.spoken, "Часть 2а")
        let other = try XCTUnwrap(PolkaTakes.stretch(of: take("b", 6, 7, day: 20), phrases: phrases, beats: beats, russian))
        XCTAssertEqual(other.shown, "6–7", "numerals on the screen (kit, «Такты числами»)")
        XCTAssertEqual(other.spoken, "такты 6–7")
        let one = try XCTUnwrap(PolkaTakes.stretch(of: take("c", 6, 6, day: 20), phrases: nil, beats: beats, russian))
        XCTAssertEqual(one.shown, "6.")
        XCTAssertNil(PolkaTakes.stretch(of: take("d", 5, 6, day: 20), phrases: phrases, beats: BarBeats(), russian), "the beats not read yet")
    }

    /// VoiceOver has the take's time in words, a clock put back gives none below nothing, and a take that stands has the time it stood at.
    func testTheTakesTimeInWords() {
        let began = Date(timeIntervalSince1970: 1_000), on = TakeRun.Stage.recording(since: began)
        XCTAssertEqual(on.seconds(at: began.addingTimeInterval(65.9)), 65)
        XCTAssertEqual(on.seconds(at: began.addingTimeInterval(-3)), 0)
        XCTAssertEqual(TakeRun.Stage.paused(at: 12.7).seconds(at: began), 12)
        XCTAssertNil(TakeRun.Stage.counting.seconds(at: began))
        XCTAssertEqual(PolkaTakes.spoken(12, russian), "12 секунд")
        XCTAssertEqual(PolkaTakes.spoken(1, .of("en")), "1 second")
    }

    /// The plaque (instruction of 30 December, part 10): a take on its way shows whatever hides the panels, but not beside its card; a take made
    /// goes with the eye and the paper, and with its card.
    func testThePlaqueStandsWhileATakeIsOnAndItsCardIsNotInView() {
        func shown(_ going: Bool, _ made: Bool, listed: Bool = false, away: Bool = false, hidden: Bool = false) -> Bool {
            PolkaTakePlaqueReader<EmptyView>.shown(going: going, made: made, listed: listed, away: away, hidden: hidden) != nil
        }
        XCTAssertTrue(shown(true, false))
        XCTAssertFalse(shown(true, false, listed: true), "its card shows it")
        XCTAssertTrue(shown(true, false, listed: true, away: true, hidden: true), "the card is away with the panels")
        XCTAssertTrue(shown(false, true))
        XCTAssertFalse(shown(false, true, away: true, hidden: true))
        XCTAssertTrue(shown(false, true, away: true), "stopped with the panels away already")
        XCTAssertFalse(shown(false, true, listed: true))
        XCTAssertTrue(shown(false, true, listed: true, away: true), "stopped with the panels away over the open card")
        XCTAssertFalse(shown(false, false))
    }

    /// «Если музыкант передвинул границу фразы, старые записи не удаляй и не переписывай: у них остаются свои такты».
    func testATakeKeepsItsBarsWhenThePhrasesBoundaryMoves() throws {
        let old = take("old", 5, 8, day: 20)
        let moved = try phrases(5, 10, cut: 7)
        let groups = PolkaTakes.groups(of: [old], at: 4 * bar..<10 * bar)
        XCTAssertEqual(groups.own, [], "the phrase is another stretch now")
        XCTAssertEqual(groups.inside, [old], "the take is still listed, inside the phrase grown")
        XCTAssertEqual(try XCTUnwrap(PolkaTakes.stretch(of: old, phrases: moved, beats: beats, russian)).shown, "5–8", "by the bars it was played at")
        XCTAssertEqual(old.onset..<old.end, 4 * bar..<8 * bar, "nothing is written over")
    }
}
