import XCTest

@testable import MotiffLab

/// How «Записать себя» lists a place's takes (Andrei's answer 1 of 22.12; kit rules 108, «Записи себя»; canvas O-03):
/// the place's own takes first, then under «Внутри фразы 2» those of the stretches inside it, each captioned with its
/// stretch, «Часть 2а» or «5–6»; the newest first in each group; a take keeps the stretch it was played at when the
/// musician moves a phrase's boundary.
final class PolkaTakeGroupsTests: XCTestCase {
    private let russian = UIText(language: "ru")
    private let bar = 1920

    /// Bars of four quarters from bar 1, one beat told for each quarter.
    private var beats: BarBeats {
        BarBeats(marks: (1...12).flatMap { bar in
            (1...4).map { BarBeats.Mark(at: Double((bar - 1) * 1920 + ($0 - 1) * 480), place: BarBeat(bar: bar, beat: $0)) }
        })
    }

    /// Phrase 2 over the bars `first`–`last`, cut in the parts а and б after the bar `cut`.
    private func phrases(_ first: Int = 5, _ last: Int = 8, cut: Int = 6) throws -> PiecePhrases {
        func span(_ from: Int, _ to: Int) -> String {
            #""onset": \#((from - 1) * bar), "end": \#(to * bar), "selectable": {"onset": \#((from - 1) * bar), "end": \#(to * bar)}"#
        }
        let parts = #"{"index": 0, "letter": "а", "name": null, \#(span(first, cut))}, {"index": 1, "letter": "б", "name": null, \#(span(cut + 1, last))}"#
        let phrase = #"{"number": 2, "name": null, \#(span(first, last)), "firstBar": \#(first), "lastBar": \#(last), "bar": \#(first), "beat": 1, "parts": [\#(parts)], "splitLetters": ["а", "б", "в"]}"#
        let state = #"{"ends": [], "cuts": [], "names": [], "partNames": [], "remembered": null}"#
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
