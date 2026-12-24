import XCTest

@testable import MotiffLab

/// «Крупно», the lanes and the place's rhythm (2.0 stage 3; PolkaRhythmModel, PolkaRhythmPanel): what the player is
/// asked to sound for «Ритм без высоты», what the card of «Крупно» says, and the place a panel names.
@MainActor
final class PolkaRhythmTests: XCTestCase {
    private func fields(_ request: String?) throws -> [String: Any] {
        try XCTUnwrap(facadeObject(try XCTUnwrap(request)))
    }

    /// «Ритм без высоты» asks music-core for the rhythm alone, of the hand chosen and in the key shown; off, the request
    /// is what it was before; a guitar version sounds as itself.
    func off_testTheRhythmAloneIsAskedOfMusicCoreWithTheHandChosen() throws {
        let both = try fields(PlayerSound(rhythm: true).request)
        XCTAssertEqual(both["of"] as? String, "rhythm")
        XCTAssertNil(both["hands"])
        let left = try fields(PlayerSound(hands: .left, rhythm: true, semitones: 2).request)
        XCTAssertEqual(left["of"] as? String, "rhythm")
        XCTAssertEqual(left["hands"] as? String, "left")
        XCTAssertEqual((left["semitones"] as? NSNumber)?.intValue, 2)
        XCTAssertNil(PlayerSound().request)
        XCTAssertEqual(PlayerSound(hands: .right).request, Player.handsRequest(.right))
        let guitar = try fields(PlayerSound(rhythm: true, guitar: GuitarPlay(level: .melody, capo: nil, strategy: .comfortable)).request)
        XCTAssertEqual(guitar["of"] as? String, "guitar")
    }

    /// The card of «Крупно» names the place's bars for a screen reader, and its way back is «К нотам».
    func off_testTheLargeCardSaysItsBars() {
        let text = UIText.current
        let words = PolkaLargeWords(text: text, beats: BarBeats())
        let label = words.cardLabel(FocusPlace(passage: ScoreSelection(onset: 0, end: 480, firstBar: 9, lastBar: 16), phrase: nil))
        XCTAssertEqual(label, text.format("polkaPiece.large.spoken", barsText(9, 16, text)))
        XCTAssertTrue(label.contains("9"))
        XCTAssertEqual(words.back(to: .notes), text["polkaPiece.large.back"])
    }

    /// The count goes to the notes' page mark by mark, as music-core wrote it.
    func off_testTheCountIsHandedToThePageAsItIs() throws {
        let count = RhythmCountAnswer(marks: [.init(at: 0, text: "1", kind: "beat"), .init(at: 240, text: "и", kind: "half")])
        let marks = try XCTUnwrap(count.argument["marks"] as? [[String: Any]])
        XCTAssertEqual(marks.map { $0["text"] as? String }, ["1", "и"])
        XCTAssertEqual(marks.map { $0["kind"] as? String }, ["beat", "half"])
        XCTAssertEqual(marks.map { $0["at"] as? Double }, [0, 240])
    }

    /// «Услышать ритм» of a finding sounds the whole bars that hold it (brief 4.6.9): a syncopation's note inside bar 2
    /// sounds bar 2, one held over the bar line sounds both bars, and a figure's bar sounds as it is; before the beats
    /// are read, the stretch itself.
    func off_testAFindingSoundsItsWholeBars() {
        let marks = [(0.0, 1, 1), (480, 1, 2), (960, 2, 1), (1440, 2, 2), (1920, 3, 1), (2400, 3, 2)]
        let beats = BarBeats(marks: marks.map { BarBeats.Mark(at: $0.0, place: BarBeat(bar: $0.1, beat: $0.2)) })
        XCTAssertEqual(PolkaRhythmFindings.wholeBars(1200..<1440, beats: beats), 960..<1920)
        XCTAssertEqual(PolkaRhythmFindings.wholeBars(1680..<2160, beats: beats), 960..<2880)
        XCTAssertEqual(PolkaRhythmFindings.wholeBars(960..<1920, beats: beats), 960..<1920)
        XCTAssertEqual(PolkaRhythmFindings.wholeBars(1200..<1440, beats: BarBeats()), 1200..<1440)
    }

    /// In «Крупно» the place always repeats (brief 4.4.10): with «Повтор» off it goes on as «Крупно» opens, goes on
    /// again when it is turned off there, and is off again as «Крупно» closes; a repeat that was on is left alone.
    func off_testTheLargePlaceRepeatsWhateverRepeatWas() {
        var off = PolkaLargeRepeat()
        XCTAssertFalse(off.toggles(open: false, cycle: false), "outside «Крупно» «Повтор» is the musician's")
        XCTAssertTrue(off.toggles(open: true, cycle: false), "«Повтор» off: on as «Крупно» opens")
        XCTAssertEqual(off.before, false)
        XCTAssertFalse(off.toggles(open: true, cycle: true), "on now: nothing more")
        XCTAssertTrue(off.toggles(open: true, cycle: false), "turned off in «Крупно»: on again")
        XCTAssertEqual(off.before, false, "what it was before «Крупно» is kept")
        XCTAssertTrue(off.toggles(open: false, cycle: true), "«Крупно» closed: off again, as the musician had it")
        XCTAssertNil(off.before)
        XCTAssertFalse(off.toggles(open: false, cycle: false))

        var on = PolkaLargeRepeat()
        XCTAssertFalse(on.toggles(open: true, cycle: true))
        XCTAssertFalse(on.toggles(open: false, cycle: true), "it was on: it stays on")
    }

    /// A count's answer is drawn only for what it was asked for (E-large-3): the count still on and the place the same.
    func off_testALateCountIsNotDrawnOverAnotherPlace() {
        let asked = PolkaCountAsk(on: true, place: 0..<1920)
        XCTAssertEqual(asked, PolkaCountAsk(on: true, place: 0..<1920))
        XCTAssertNotEqual(asked, PolkaCountAsk(on: true, place: 1920..<3840), "another place chosen while music-core answered")
        XCTAssertNotEqual(asked, PolkaCountAsk(on: false, place: 0..<1920), "the count turned off meanwhile")
        XCTAssertNotEqual(asked, PolkaCountAsk(on: true, place: nil), "the place taken away")
    }

    /// The page keys and pedals (behavior.md, 4.2.3): in «Крупно» they go from place to place however the pages turn;
    /// outside it they turn the page in «По страницам» and are not the notes' in «Лентой».
    func off_testThePedalGoesFromPlaceToPlaceInLarge() {
        XCTAssertEqual(PageKeyUse.of(turnsPages: true, focused: true), .place)
        XCTAssertEqual(PageKeyUse.of(turnsPages: false, focused: true), .place)
        XCTAssertEqual(PageKeyUse.of(turnsPages: true, focused: false), .turn)
        XCTAssertNil(PageKeyUse.of(turnsPages: false, focused: false))
    }
}
