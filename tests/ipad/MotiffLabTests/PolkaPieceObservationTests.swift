import Foundation
import XCTest

@testable import MotiffLab

/// The one observation at a piece's first opening (#1131; canvas B-01, B-02), on the kit's piece, whose beginning comes
/// back. What music-core finds and for which pieces is BeginningFacadeTests'.
@MainActor
final class PolkaPieceObservationTests: XCTestCase {
    private var defaults: UserDefaults!
    private var session: PolkaPieceSession!
    private var revealed: [Double] = []

    override func setUp() async throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaPieceObservationTests"))
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        session = PolkaPieceSession(piece: piece)
        let page = RecordingScorePage()
        page.called = { [weak self] command, argument in
            if command == .reveal, let start = (argument as? [String: Any])?["start"] as? Double { self?.revealed.append(start) }
        }
        session.score.scorePage = page
        session.score.show(piece)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: "PolkaPieceObservationTests")
        _ = MusicCore.close(piece: session.piece.id)
        session = nil
    }

    private func made(allowed: Bool = true) -> (PolkaPieceObservation, PolkaObservationSwitch) {
        let choice = PolkaObservationSwitch(store: defaults)
        choice.on = allowed
        return (PolkaPieceObservation(piece: session.piece, score: session.score, text: UIText(language: "ru"), allowed: choice), choice)
    }

    func testItShowsOnceForAPieceAndItsPlacesOnlyWhenAsked() async throws {
        let (observation, _) = made()
        let offered = await observation.offer(in: defaults)
        XCTAssertTrue(offered)
        let fact = try XCTUnwrap(observation.shown)
        XCTAssertEqual(fact.text, "Начало, похоже, ещё вернётся.")
        XCTAssertTrue(session.score.ringed.isEmpty, "nothing is marked before «Показать»")

        observation.show()
        XCTAssertEqual(session.score.ringed, fact.places)
        XCTAssertTrue(observation.marks(session.score.ringed))
        await until { !self.revealed.isEmpty }
        XCTAssertEqual(revealed, [fact.places[1].onset], "the first return comes into view")

        observation.close()
        XCTAssertNil(observation.shown)
        XCTAssertTrue(session.score.ringed.isEmpty)
        let again = await made().0.offer(in: defaults)
        XCTAssertFalse(again, "never again for this piece")
    }

    /// Its × takes away its own rings, not those of an answer that came after them.
    func testItsCrossLeavesTheBarsOfAnAnswer() async throws {
        let (observation, _) = made()
        _ = await observation.offer(in: defaults)
        observation.show()
        let answer = Fact.Place(label: "", onset: 0, end: 480, noteIds: [])
        session.score.highlight([answer], scroll: false)
        observation.close()
        XCTAssertEqual(session.score.ringed, [answer])
    }

    func testTurnedOffItNeverShowsAndGoes() async throws {
        let off = await made(allowed: false).0.offer(in: defaults)
        XCTAssertFalse(off)
        XCTAssertFalse(PolkaObservationSwitch(store: defaults).on, "kept on this iPad")

        let (observation, choice) = made()
        let offered = await observation.offer(in: defaults)
        XCTAssertTrue(offered, "turned on again, a piece that has not shown it does")
        observation.show()
        choice.on = false
        XCTAssertNil(observation.shown)
        XCTAssertTrue(session.score.ringed.isEmpty)
    }

    func testAPieceWithTheMusiciansPhrasesHasNone() async throws {
        KitPiece.markPhrases(of: session.piece.id)
        let offered = await made().0.offer(in: defaults)
        XCTAssertFalse(offered)
    }
}
