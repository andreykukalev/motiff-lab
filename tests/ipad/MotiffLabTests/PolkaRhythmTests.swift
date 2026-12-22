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
    func testTheRhythmAloneIsAskedOfMusicCoreWithTheHandChosen() throws {
        let both = try fields(Player.notesRequest(hands: .both, guitar: nil, voices: .all, rhythm: true))
        XCTAssertEqual(both["of"] as? String, "rhythm")
        XCTAssertNil(both["hands"])
        let left = try fields(Player.notesRequest(hands: .left, guitar: nil, voices: .all, semitones: 2, rhythm: true))
        XCTAssertEqual(left["of"] as? String, "rhythm")
        XCTAssertEqual(left["hands"] as? String, "left")
        XCTAssertEqual((left["semitones"] as? NSNumber)?.intValue, 2)
        XCTAssertNil(Player.notesRequest(hands: .both, guitar: nil, voices: .all, rhythm: false))
        XCTAssertEqual(Player.notesRequest(hands: .right, guitar: nil, voices: .all, rhythm: false), Player.handsRequest(.right))
        let guitar = try fields(Player.notesRequest(hands: .both, guitar: GuitarPlay(level: .melody, capo: nil, strategy: .comfortable), voices: .all, rhythm: true))
        XCTAssertEqual(guitar["of"] as? String, "guitar")
    }

    /// The card of «Крупно» names the place's bars for a screen reader, and its way back is «К нотам».
    func testTheLargeCardSaysItsBars() {
        let text = UIText.current
        let words = PolkaLargeWords(text: text)
        let label = words.cardLabel(FocusPlace(firstBar: 9, lastBar: 16, phrase: nil))
        XCTAssertEqual(label, text.format("polkaPiece.large.spoken", barsText(9, 16, text)))
        XCTAssertTrue(label.contains("9"))
        XCTAssertEqual(words.back(to: .notes), text["polkaPiece.large.back"])
    }

    /// The count goes to the notes' page mark by mark, as music-core wrote it.
    func testTheCountIsHandedToThePageAsItIs() throws {
        let count = RhythmCountAnswer(marks: [.init(at: 0, text: "1", kind: "beat"), .init(at: 240, text: "и", kind: "half")])
        let marks = try XCTUnwrap(count.argument["marks"] as? [[String: Any]])
        XCTAssertEqual(marks.map { $0["text"] as? String }, ["1", "и"])
        XCTAssertEqual(marks.map { $0["kind"] as? String }, ["beat", "half"])
        XCTAssertEqual(marks.map { $0["at"] as? Double }, [0, 240])
    }

    /// A panel names no place while none is chosen (its row under the header is not drawn).
    func testAPanelNamesNoPlaceWithoutOne() {
        XCTAssertNil(PolkaPanelPlace(chosen: nil, text: UIText.current))
    }

    /// «Услышать ритм» of a finding sounds the whole bars that hold it (brief 4.6.9): a syncopation's note inside bar 2
    /// sounds bar 2, one held over the bar line sounds both bars, and a figure's bar sounds as it is; before the beats
    /// are read, the stretch itself.
    func testAFindingSoundsItsWholeBars() {
        let marks = [(0.0, 1, 1), (480, 1, 2), (960, 2, 1), (1440, 2, 2), (1920, 3, 1), (2400, 3, 2)]
        let beats = BarBeats(marks: marks.map { BarBeats.Mark(at: $0.0, place: BarBeat(bar: $0.1, beat: $0.2)) })
        XCTAssertEqual(PolkaRhythmModel.wholeBars(1200..<1440, beats: beats), 960..<1920)
        XCTAssertEqual(PolkaRhythmModel.wholeBars(1680..<2160, beats: beats), 960..<2880)
        XCTAssertEqual(PolkaRhythmModel.wholeBars(960..<1920, beats: beats), 960..<1920)
        XCTAssertEqual(PolkaRhythmModel.wholeBars(1200..<1440, beats: BarBeats()), 1200..<1440)
    }
}
