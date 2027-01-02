import XCTest

@testable import MotiffLab

/// The facade's answers of a place's rhythm as data (tests/contracts/facade-answers/rhythm.json, read as
/// FacadeAnswerFixturesTests reads its files): they decode into the app's typed answers (RhythmAnswers.swift) and from
/// those into what the pages and the panel read.
final class RhythmAnswerFixturesTests: FacadeFixturesCase {
    /// The chosen place's rhythm (2.0 stage 3): the count for the notes' page, the two hands for the roll's, and how the
    /// place is made for its panel; the rhythm alone decodes as any playback score, each hand on one pitch.
    func testThePlacesRhythmDecodes() throws {
        let playback = try XCTUnwrap(FacadeAnswerFixturesTests.answers("rhythm", call: "playback").first).text
        let alone = PlaybackScore(try XCTUnwrap(FacadeAnswer.decode(PlaybackAnswer.self, playback, of: "playback"), "\(reported)"))
        XCTAssertEqual(Set(alone.notes.map(\.pitch)).count, 2, "the right hand's sound and the left's")

        let counted = try XCTUnwrap(FacadeAnswerFixturesTests.answers("rhythm", call: "rhythm.count").first).text
        let count = try XCTUnwrap(FacadeAnswer.decode(RhythmCountAnswer.self, counted, of: "rhythm.count"), "\(reported)")
        XCTAssertEqual(count.marks.first?.text, "1")
        XCTAssertEqual(count.marks.first?.kind, "beat")
        XCTAssertEqual((count.argument(top: false)["marks"] as? [[String: Any]])?.count, count.marks.count)
        XCTAssertEqual(count.marks.map(\.at), count.marks.map(\.at).sorted())

        let lanes = try XCTUnwrap(FacadeAnswerFixturesTests.answers("rhythm", call: "rhythm.hands").first).text
        let hands = try XCTUnwrap(FacadeAnswer.decode(RhythmHandsAnswer.self, lanes, of: "rhythm.hands"), "\(reported)")
        XCTAssertEqual(hands.bars.map(\.number), [1, 2, 3, 4])
        XCTAssertFalse(hands.right.isEmpty)
        XCTAssertFalse(hands.left.isEmpty)
        XCTAssertEqual(Set(hands.argument.keys), ["bars", "beats", "right", "left", "together"], "what the roll's page reads")

        let made = try XCTUnwrap(FacadeAnswerFixturesTests.answers("rhythm", call: "rhythm.place").first).text
        let place = try XCTUnwrap(FacadeAnswer.decode(RhythmPlaceAnswer.self, made, of: "rhythm.place"), "\(reported)")
        XCTAssertFalse(place.patterns.isEmpty && place.syncopations.isEmpty)
        XCTAssertNotNil(place.patterns.first?.figure)
        XCTAssertNotNil(place.patterns.first?.spoken)
        XCTAssertEqual(reported, [])
    }

    /// A syncopation (the example's bars have none) carries the place as the screen writes it and as VoiceOver says it,
    /// both music-core's (kit «Такты числами»).
    func testASyncopationDecodesWithItsLabelAndItsWords() throws {
        let made = """
        {"patterns": [], "syncopations": [{"label": "after 1.1, held into 1.2", "spoken": "bar 1, after beat 1, held into beat 2",
          "onset": 240, "end": 720, "noteIds": ["b"]}], "inferred": false}
        """
        let place = try XCTUnwrap(FacadeAnswer.decode(RhythmPlaceAnswer.self, made, of: "rhythm.place"), "\(reported)")
        XCTAssertEqual(place.syncopations.map(\.label), ["after 1.1, held into 1.2"])
        XCTAssertEqual(place.syncopations.map(\.spoken), ["bar 1, after beat 1, held into beat 2"])
        XCTAssertEqual(reported, [])
    }
}
