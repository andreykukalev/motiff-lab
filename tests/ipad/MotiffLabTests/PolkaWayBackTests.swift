import XCTest

@testable import MotiffLab

/// The way back to the place left (PolkaWayBack; kit behaviour, «Уйти и вернуться»; canvas NE-05…NE-09; issue #1418): the rule of where it leads
/// (`Way`), and on the kit's piece what comes back with the place.
@MainActor
final class PolkaWayBackTests: XCTestCase {
    private typealias Way = PolkaWayBack.Way

    /// Two own phrases, and places that are none.
    private let phrase = 0.0..<1_920.0, other = 1_920.0..<3_840.0
    private let episodes: [Range<Double>] = [3_840..<5_760, 5_760..<7_680, 480..<960]

    private func stood(_ place: Range<Double>?, cursor: Double = 0) -> PolkaWayBack.Stood {
        PolkaWayBack.Stood(place: place.map { SelectionSpan(onset: $0.lowerBound, end: $0.upperBound) }, cursor: cursor, repeats: true,
                           hands: .right, tempo: 0.6, leadBar: false)
    }

    /// The way after the musician was at each of `places` in turn, nil for a place taken off; the cursor tells one leaving from another.
    private func way(through places: [Range<Double>?]) -> Way {
        var way = Way()
        for (at, step) in zip(places, places.dropFirst()).enumerated() {
            way.leave(stood(step.0, cursor: Double(at)), for: step.1) { [phrase, other].contains($0) }
        }
        return way
    }

    func testThroughAnyPlacesItLeadsToTheOwnPhraseTheyBeganAt() {
        let way = way(through: [phrase] + episodes)
        XCTAssertEqual(way.leads(from: episodes[2]), stood(phrase, cursor: 0), "as the piece stood when the phrase was left")
        XCTAssertEqual(self.way(through: [phrase, episodes[0], other, episodes[1]]).leads(from: episodes[1])?.place?.ticks, other,
                       "another own phrase left: to it")
        XCTAssertEqual(self.way(through: [phrase, other]).leads(from: other)?.place?.ticks, phrase)
    }

    func testWithNoOwnPhraseItLeadsToThePlaceBefore() {
        XCTAssertNil(way(through: [nil, episodes[0]]).leads(from: episodes[0]))
        XCTAssertEqual(way(through: episodes).leads(from: episodes[2])?.place?.ticks, episodes[1])
    }

    func testAPlaceTakenOffComesBackAndAnotherPlaceLeadsToThePhraseAgain() {
        let off = way(through: [phrase, episodes[0], nil])
        XCTAssertEqual(off.leads(from: nil)?.place?.ticks, episodes[0])
        XCTAssertEqual(way(through: [phrase, episodes[0], nil, episodes[1]]).leads(from: episodes[1])?.place?.ticks, phrase)
        XCTAssertEqual(way(through: [phrase, nil, episodes[1]]).leads(from: episodes[1]), stood(phrase, cursor: 0))
    }

    func testThePhraseComeToByAnotherWayLeadsToThePlaceLeftForIt() {
        XCTAssertEqual(way(through: [phrase, episodes[0], phrase]).leads(from: phrase)?.place?.ticks, episodes[0])
        XCTAssertNil(way(through: [phrase, nil, phrase]).leads(from: phrase), "nothing was left for it")
    }

    /// A place a tool took by itself is none of the musician's: the way leads as with no place, but never to that very place.
    func testWithAToolsPlaceItLeadsAsWithNoneAndNeverToIt() {
        let off = way(through: [phrase, episodes[0], nil])
        XCTAssertEqual(off.leads(from: nil, taken: other)?.place?.ticks, episodes[0])
        XCTAssertEqual(off.leads(from: nil, taken: episodes[0])?.place?.ticks, phrase, "the one taken off stands already")
        XCTAssertNil(way(through: [phrase, nil]).leads(from: nil, taken: phrase))
    }

    // MARK: - On the piece

    private func opened() async throws -> (kit: OpenedKitSession, session: PolkaPieceSession, phrase: PhrasePlace, cursor: Double) {
        let kit = try await OpenedKitSession.open()
        let (session, phrase) = (kit.session, PhrasePlace(unit: kit.units[1]))
        session.phrases.choose(phrase)
        await until { session.player.selection == phrase.span }
        session.player.sound.hands = .right
        session.player.tempo.share = 0.6
        let cursor = phrase.span.lowerBound + 720
        session.player.apply(.place(cursor))
        await until { abs(session.player.tick - cursor) < 1 }
        return (kit, session, phrase, cursor)
    }

    private func chosen(_ session: PolkaPieceSession) -> Range<Double>? {
        session.score.selectionModel.selection.map { $0.onset..<$0.end }
    }

    /// Acceptance test 11, steps 1 to 4: the cursor, the repeat, the hand, the speed and «+1 перед местом» come back with the phrase; once
    /// more, the bar; three bars later, the phrase.
    func testOneTouchBringsBackAllThatStoodWithThePlace() async throws {
        let (kit, session, phrase, cursor) = try await opened()
        defer { kit.close() }
        session.toggleLeadBar()
        await until { session.player.selection?.lowerBound != phrase.span.lowerBound }
        let sounded = session.player.selection
        session.chooseBar(12)
        await until { self.chosen(session) != phrase.span && session.wayBack.leads != nil }
        let bar = try XCTUnwrap(chosen(session))
        session.player.sound.hands = .both
        session.player.tempo.share = 1
        session.player.apply(.cycle)
        session.toggleLeadBar()

        session.wayBack.go()
        await until { self.chosen(session) == phrase.span && abs(session.player.tick - cursor) < 1 }
        XCTAssertEqual(session.phrases.place, phrase)
        XCTAssertEqual(session.player.tick, cursor, accuracy: 1)
        XCTAssertTrue(session.player.cycle)
        XCTAssertEqual(session.player.sound.hands, .right)
        XCTAssertEqual(session.player.tempo.share, 0.6)
        XCTAssertTrue(session.leadBar)
        XCTAssertEqual(session.player.selection, sounded, "with the bar before it")
        XCTAssertNil(session.notice)

        session.wayBack.go()
        await until { self.chosen(session) == bar }
        XCTAssertEqual(chosen(session), bar, "the way leads where it came from")
        XCTAssertFalse(session.player.cycle)
        XCTAssertEqual(session.player.tempo.share, 1)
        XCTAssertFalse(session.leadBar)

        for number in 13...15 {
            session.chooseBar(number)
            await until { session.score.selectionModel.selection?.firstBar == number }
        }
        XCTAssertEqual(session.wayBack.leads?.place?.ticks, phrase.span)
        XCTAssertEqual(session.wayBack.leads?.cursor ?? -1, cursor, accuracy: 1)
    }

    /// NE-06: the empty frame on the map stands where the button leads, by phrases and by pages;
    func testTheMapShowsThePlaceLeft() async throws {
        let (kit, session, phrase, _) = try await opened()
        defer { kit.close() }
        XCTAssertNil(PolkaPieceMap(session: session).what.left)
        session.chooseBar(12)
        await until { session.wayBack.leads != nil }
        for by in [PolkaPieceLeafing.By.phrases, .pages] {
            session.phrases.leafing.choose(by)
            XCTAssertEqual(PolkaPieceMap(session: session).what.left, phrase.span)
            XCTAssertEqual(PolkaPieceMap(session: session).what.place, chosen(session))
        }
    }

    /// A touch that was the palm's leaves no way back behind it.
    func testThePalmsPlaceLeavesNoWay() async throws {
        let (kit, session, phrase, _) = try await opened()
        defer { kit.close() }
        let putBack = PolkaPalm(session).cursorStands(before: nil)
        session.chooseBar(12)
        await until { session.wayBack.leads != nil }
        XCTAssertEqual(session.wayBack.leads?.place?.ticks, phrase.span)
        putBack(false)
        XCTAssertEqual(session.wayBack.way, PolkaWayBack.Way())
    }

    /// NT-09: with no place left the button leads to the cursor out of sight, and is gone as the cursor shows; a place left comes first.
    func testTheButtonLeadsToTheCursorOutOfSightAndToThePlaceBeforeIt() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let session = kit.session
        let bar = try XCTUnwrap(session.player.barBeats.span(bars: 12...12))
        XCTAssertFalse(session.wayBack.stands)
        session.score.handle(.playheadAway(bar.lowerBound))
        XCTAssertTrue(session.wayBack.stands)
        XCTAssertNil(session.wayBack.leads)
        let words = try XCTUnwrap(PolkaPieceShelfBack.words(ofCursor: XCTUnwrap(session.wayBack.cursorAway), beats: session.player.barBeats, session.text))
        XCTAssertEqual(words.shown, session.text.format("polkaPiece.wayBack.bar", "12"))
        session.phrases.choose(PhrasePlace(unit: kit.units[0]))
        await until { self.chosen(session) != nil }
        session.chooseBar(12)
        await until { session.wayBack.leads != nil }
        XCTAssertEqual(session.wayBack.leads?.place?.ticks, PhrasePlace(unit: kit.units[0]).span)
        session.score.handle(.playheadAway(-1))
        XCTAssertNil(session.wayBack.cursorAway)
    }

    /// NE-05…NE-08: «Назад к» and the bars, one bar without its point; VoiceOver has an own phrase by its name too.
    func testTheButtonSaysWhereItLeads() async throws {
        let (kit, session, phrase, _) = try await opened()
        defer { kit.close() }
        let (phrases, beats) = (session.score.selectionModel.phrases, session.player.barBeats)
        let own = try XCTUnwrap(PolkaPieceShelfBack.words(of: stood(phrase.span), phrases: phrases, beats: beats, session.text))
        let address = try XCTUnwrap(beats.address(of: phrase.span))
        XCTAssertEqual(own.shown, address.written(session.text, one: "polkaPiece.wayBack.bar", many: "polkaPiece.wayBack.bars"))
        XCTAssertEqual(own.spoken, phrase.spoken(in: beats, session.text))
        let bar = try XCTUnwrap(beats.span(bars: 12...12))
        let bars = try XCTUnwrap(PolkaPieceShelfBack.words(of: stood(bar), phrases: phrases, beats: beats, session.text))
        XCTAssertEqual(bars.shown, session.text.format("polkaPiece.wayBack.bar", "12"))
    }
}
