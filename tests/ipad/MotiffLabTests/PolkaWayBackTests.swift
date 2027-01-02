import XCTest

@testable import MotiffLab

/// The place left (PolkaWayBack; kit behaviour, «Уйти и вернуться»; canvas NE-06; issue #1418): the rule of which it is (`Way`), and on the kit's
/// piece the map's empty frame over it.
@MainActor
final class PolkaWayBackTests: XCTestCase {
    private typealias Way = PolkaWayBack.Way

    /// Two own phrases, and places that are none.
    private let phrase = 0.0..<1_920.0, other = 1_920.0..<3_840.0
    private let episodes: [Range<Double>] = [3_840..<5_760, 5_760..<7_680, 480..<960]

    /// The way after the musician was at each of `places` in turn, nil for a place taken off.
    private func way(through places: [Range<Double>?]) -> Way {
        var way = Way()
        for (left, place) in zip(places, places.dropFirst()) {
            way.leave(left, for: place) { [phrase, other].contains($0) }
        }
        return way
    }

    func testThroughAnyPlacesItLeadsToTheOwnPhraseTheyBeganAt() {
        let way = way(through: [phrase] + episodes)
        XCTAssertEqual(way.leads(from: episodes[2]), phrase)
        XCTAssertEqual(self.way(through: [phrase, episodes[0], other, episodes[1]]).leads(from: episodes[1]), other,
                       "another own phrase left: to it")
        XCTAssertEqual(self.way(through: [phrase, other]).leads(from: other), phrase)
    }

    func testWithNoOwnPhraseItLeadsToThePlaceBefore() {
        XCTAssertNil(way(through: [nil, episodes[0]]).leads(from: episodes[0]))
        XCTAssertEqual(way(through: episodes).leads(from: episodes[2]), episodes[1])
    }

    func testAPlaceTakenOffComesBackAndAnotherPlaceLeadsToThePhraseAgain() {
        let off = way(through: [phrase, episodes[0], nil])
        XCTAssertEqual(off.leads(from: nil), episodes[0])
        XCTAssertEqual(way(through: [phrase, episodes[0], nil, episodes[1]]).leads(from: episodes[1]), phrase)
        XCTAssertEqual(way(through: [phrase, nil, episodes[1]]).leads(from: episodes[1]), phrase)
    }

    func testThePhraseComeToByAnotherWayLeadsToThePlaceLeftForIt() {
        XCTAssertEqual(way(through: [phrase, episodes[0], phrase]).leads(from: phrase), episodes[0])
        XCTAssertNil(way(through: [phrase, nil, phrase]).leads(from: phrase), "nothing was left for it")
    }

    /// A place a tool took by itself is none of the musician's: the way leads as with no place, but never to that very place.
    func testWithAToolsPlaceItLeadsAsWithNoneAndNeverToIt() {
        let off = way(through: [phrase, episodes[0], nil])
        XCTAssertEqual(off.leads(from: nil, taken: other), episodes[0])
        XCTAssertEqual(off.leads(from: nil, taken: episodes[0]), phrase, "the one taken off stands already")
        XCTAssertNil(way(through: [phrase, nil]).leads(from: nil, taken: phrase))
    }

    // MARK: - On the piece

    private func opened() async throws -> (kit: OpenedKitSession, session: PolkaPieceSession, phrase: PhrasePlace) {
        let kit = try await OpenedKitSession.open()
        let (session, phrase) = (kit.session, PhrasePlace(unit: kit.units[1]))
        session.phrases.choose(phrase)
        await until { session.player.selection == phrase.span }
        return (kit, session, phrase)
    }

    private func chosen(_ session: PolkaPieceSession) -> Range<Double>? {
        session.score.selectionModel.selection.map { $0.onset..<$0.end }
    }

    /// NE-06: the empty frame on the map stands over the place left, by phrases and by pages.
    func testTheMapShowsThePlaceLeft() async throws {
        let (kit, session, phrase) = try await opened()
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
        let (kit, session, phrase) = try await opened()
        defer { kit.close() }
        let putBack = PolkaPalm(session).cursorStands(before: nil)
        session.chooseBar(12)
        await until { session.wayBack.leads != nil }
        XCTAssertEqual(session.wayBack.leads, phrase.span)
        putBack(false)
        XCTAssertEqual(session.wayBack.way, PolkaWayBack.Way())
    }
}
