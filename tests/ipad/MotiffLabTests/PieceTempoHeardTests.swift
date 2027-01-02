import Combine
import XCTest

@testable import MotiffLab

/// The piece's own tempo corrected in the tempo's window (PolkaPieceOwnTempo) is what the open piece's player goes by, and so
/// what the shelf says: its share of the piece's stays, 1.0.
@MainActor
final class PieceTempoHeardTests: XCTestCase {
    func testAPiecesTempoCorrectedIsWhatSounds() async throws {
        let kit = try await OpenedKitSession.open(sound: false)
        defer { kit.close() }
        let session = kit.session, tempo = session.player.tempo
        let heard = expectation(description: "the player read the piece again at 90")
        let following = tempo.$reading.first { $0?.perMinute.rounded() == 90 }.sink { _ in heard.fulfill() }
        let taken = await session.score.setPieceTempo(90)
        XCTAssertTrue(taken)
        await fulfillment(of: [heard], timeout: 10)
        following.cancel()
        XCTAssertEqual(tempo.reading?.player, 90)
        XCTAssertEqual(tempo.share, TempoShare.whole)
    }
}
