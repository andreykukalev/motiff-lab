import XCTest

@testable import MotiffLab

/// When a piece opened as it was left stops asking where to begin, or never asks (`PolkaPieceAsLeft.asking`; #1439; canvas
/// NT-01), on the kit's piece left at its second phrase.
@MainActor
final class PolkaWhereToBeginTests: XCTestCase {
    private var kit: OpenedKitSession?

    override func tearDown() async throws {
        kit?.close()
        kit = nil
        try await super.tearDown()
    }

    /// The kit's piece back at its second phrase, where it was left, and the phrase's place; opened from a label, not `asks`.
    private func left(asks: Bool = true) async throws -> (session: PolkaPieceSession, place: Range<Double>) {
        let kit = try await OpenedKitSession.open()
        self.kit = kit
        kit.session.score.rendered = true
        let place = PhrasePlace(unit: kit.units[1]).span
        await kit.leave(passage: place, at: place.lowerBound)
        await kit.session.offers.asLeft.resume(asks: asks)
        return (kit.session, place)
    }

    /// The first touch of the notes gives way to the usual middle, on the very beat the piece was left at too.
    func testATouchOfTheNotesAnswers() async throws {
        try await answers { session, place in session.score.placeTapped?(place.lowerBound..<(place.lowerBound + 480)) }
    }

    /// So does the phrase the piece was left at, chosen again by its number, which changes no place.
    func testTheSamePhraseChosenAgainAnswers() async throws {
        try await answers { session, _ in session.score.phraseSigns.pickPhrase(2) }
    }

    /// The same by its label's sign.
    func testTheSignOfTheSamePlaceAnswers() async throws {
        try await answers { session, place in session.labels.signTapped(place, at: .zero) }
    }

    private func answers(_ act: (PolkaPieceSession, Range<Double>) -> Void) async throws {
        let (session, place) = try await left()
        XCTAssertNotNil(session.offers.asLeft.asking, "its own return is no choice")
        act(session, place)
        await until { session.offers.asLeft.asking == nil }
        XCTAssertNil(session.offers.asLeft.asking)
        XCTAssertEqual(session.phrases.place?.span, place, "the place stays")
    }

    /// Opened from a label, the piece is not asked where to begin, at the very place it was left at too.
    func testAPieceOpenedFromALabelAsksNothing() async throws {
        let (session, place) = try await left(asks: false)
        XCTAssertEqual(session.phrases.place?.span, place)
        XCTAssertNil(session.offers.asLeft.asking)
    }
}
