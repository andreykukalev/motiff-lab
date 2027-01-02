import XCTest

@testable import MotiffLab

/// The place's rhythm (2.0 stage 3; PolkaRhythmModel, PolkaRhythmContents): what the player is
/// asked to sound for «Ритм без высоты», and the count over the place.
@MainActor
final class PolkaRhythmTests: XCTestCase {
    private func fields(_ request: String?) throws -> [String: Any] {
        try XCTUnwrap(facadeObject(try XCTUnwrap(request)))
    }

    /// «Ритм без высоты» asks music-core for the rhythm alone, of the hand chosen and in the key shown; off, the request
    /// is what it was before; a guitar version sounds as itself.
    func testTheRhythmAloneIsAskedOfMusicCoreWithTheHandChosen() throws {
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

    /// The count goes to the notes' page mark by mark, as music-core wrote it.
    func testTheCountIsHandedToThePageAsItIs() throws {
        let count = RhythmCountAnswer(marks: [.init(at: 0, text: "1", kind: "beat"), .init(at: 240, text: "и", kind: "half")], changes: [240], noMeter: false)
        let argument = count.argument(top: true)
        XCTAssertEqual(argument["changes"] as? [Double], [240])
        XCTAssertEqual(argument["top"] as? Bool, true)
        let marks = try XCTUnwrap(argument["marks"] as? [[String: Any]])
        XCTAssertEqual(marks.map { $0["text"] as? String }, ["1", "и"])
        XCTAssertEqual(marks.map { $0["kind"] as? String }, ["beat", "half"])
        XCTAssertEqual(marks.map { $0["at"] as? Double }, [0, 240])
    }

    /// «Услышать ритм» of a finding sounds the whole bars that hold it (brief 4.6.9): a syncopation's note inside bar 2
    /// sounds bar 2, one held over the bar line sounds both bars, and a figure's bar sounds as it is; before the beats
    /// are read, the stretch itself.
    func testAFindingSoundsItsWholeBars() {
        let marks = [(0.0, 1, 1), (480, 1, 2), (960, 2, 1), (1440, 2, 2), (1920, 3, 1), (2400, 3, 2)]
        let beats = BarBeats(marks: marks.map { BarBeats.Mark(at: $0.0, place: BarBeat(bar: $0.1, beat: $0.2)) })
        XCTAssertEqual(PolkaRhythmFindings.wholeBars(1200..<1440, beats: beats), 960..<1920)
        XCTAssertEqual(PolkaRhythmFindings.wholeBars(1680..<2160, beats: beats), 960..<2880)
        XCTAssertEqual(PolkaRhythmFindings.wholeBars(960..<1920, beats: beats), 960..<1920)
        XCTAssertEqual(PolkaRhythmFindings.wholeBars(1200..<1440, beats: BarBeats()), 1200..<1440)
    }

    /// A count's answer is drawn only for what it was asked for (E-large-3): the count still on and the place the same.
    func testALateCountIsNotDrawnOverAnotherPlace() {
        let shown = PolkaShownWhere(rest: .pageTop)
        let asked = PolkaCountAsk(on: true, at: shown, place: 0..<1920)
        XCTAssertEqual(asked.stretch, .chosen)
        XCTAssertEqual(asked, PolkaCountAsk(on: true, at: shown, place: 0..<1920))
        XCTAssertNotEqual(asked, PolkaCountAsk(on: true, at: shown, place: 1920..<3840), "another place chosen while music-core answered")
        XCTAssertNotEqual(asked, PolkaCountAsk(on: false, at: shown, place: 0..<1920), "the count turned off meanwhile")
        XCTAssertEqual(PolkaCountAsk(on: true, at: shown, place: nil).stretch, .pageTop, "the place taken away: the top of the page")
    }

    /// The whole piece's count is not asked for again as places are chosen.
    func testTheWholePieceIsCountedOnceWhateverIsChosen() {
        var shown = PolkaShownWhere(rest: .pageTop)
        shown.choose(.piece)
        XCTAssertEqual(PolkaCountAsk(on: true, at: shown, place: 0..<1920), PolkaCountAsk(on: true, at: shown, place: nil))
    }
}

/// Where the count and the names stand (canvas TL-03; instruction of 30 December, part 10).
final class PolkaShownWhereTests: XCTestCase {
    func testWithNothingChosenEachToolHasItsOwnStretchAndAPlaceTakesIt() {
        for rest in [PolkaShownWhere.Stretch.pageTop, .piece] {
            var shown = PolkaShownWhere(rest: rest)
            XCTAssertEqual(shown.stretch(hasPlace: false), rest)
            shown.placeChosen()
            XCTAssertEqual(shown.stretch(hasPlace: true), .chosen)
            XCTAssertEqual(shown.stretch(hasPlace: false), rest, "the place taken off")
        }
    }

    func testTheWholePieceStaysAsPlacesAreChosenAndTheTopOfThePageDoesNot() {
        var shown = PolkaShownWhere(rest: .pageTop)
        shown.choose(.piece)
        shown.placeChosen()
        XCTAssertEqual(shown.stretch(hasPlace: true), .piece)
        shown.choose(.pageTop)
        XCTAssertEqual(shown.stretch(hasPlace: true), .pageTop, "chosen with a place there")
        shown.placeChosen()
        XCTAssertEqual(shown.stretch(hasPlace: true), .chosen, "another place chosen")
    }

    func testThePlacesFiguresAreCountedInWords() {
        XCTAssertEqual(PolkaRhythmFacts.patternsHere(2, UIText.of("ru")), "В этом месте два ритмических рисунка.")
        XCTAssertEqual(PolkaRhythmFacts.patternsHere(1, UIText.of("en")), "This place has one rhythmic figure.")
    }
}
