import XCTest

@testable import MotiffLab

/// What a change of the stack says to the musician's other iPads (0054; docs/stack-file.md, "Actions"), pure.
final class StackSharingTests: XCTestCase {
    private func stack(_ ids: String, of playlist: String? = nil) -> PieceStack {
        PieceStack.of(playlist, ids.map { PieceStack.Item(id: String($0), file: "\($0).motiff.json") })
    }

    /// `changes` made one after another from an empty stack, each a second after the one before.
    private func shared(_ changes: PieceStack..., from sharing: StackSharing = StackSharing()) -> SharedStack {
        var (before, now, noted) = (PieceStack(), Int64(1000), sharing)
        for after in changes {
            noted = noted.noting(from: before, to: after, at: now)
            (before, now) = (after, now + 1000)
        }
        return noted.shared(before)
    }

    func testEachPieceHasItsLastAction() {
        let said = shared(stack("abc"), stack("ac"), stack("a"), stack("ab"))
        XCTAssertEqual(said.pieces, [.init(id: "a", at: 1000), .init(id: "b", at: 4000)])
        XCTAssertEqual(said.removed, [.init(id: "c", at: 3000)])
        XCTAssertEqual(said.arranged, 0, "put at the end, a piece changes no order")
    }

    func testAnotherOrderIsNotedAlsoOfAPiecePutBackAtItsPlace() {
        XCTAssertEqual(shared(stack("abc"), stack("cab")).arranged, 2000)
        XCTAssertEqual(shared(stack("abc"), stack("ac"), stack("abc")).arranged, 3000)
        XCTAssertEqual(shared(stack("abc"), stack("cab")).pieces.map(\.at), [1000, 1000, 1000], "a move puts nothing")
    }

    func testThePlaylistIsNotedWhenItChangesToNoneToo() {
        XCTAssertEqual(shared(stack("a", of: "list_1"), stack("ab", of: "list_1")).linked, 1000)
        XCTAssertEqual(shared(stack("a", of: "list_1"), PieceStack()).linked, 2000)
    }

    /// This iPad's clock is years behind, or the server's is ahead of it: what was done after seeing a change is later.
    func testAnActionIsLaterThanAllThisIPadHasSeen() {
        let seen = StackSharing(SharedStack(pieces: [.init(id: "a", at: 9000)]), StackOnline(clock: 0))
        XCTAssertEqual(seen.noting(from: stack("a"), to: PieceStack(), at: 10).shared(PieceStack()).removed, [.init(id: "a", at: 9001)])
        let ahead = StackSharing(SharedStack(), StackOnline(clock: 5000))
        XCTAssertEqual(ahead.noting(from: PieceStack(), to: stack("a"), at: 10).shared(stack("a")).pieces, [.init(id: "a", at: 5010)])
    }

    func testTheStackSaysWhatTheSyncGaveIt() {
        let given = SharedStack(pieces: [.init(id: "a", at: 3)], removed: [.init(id: "x", at: 9), .init(id: "b", at: 5), .init(id: "c", at: 5)], arranged: 7, playlist: "list_1", linked: 8)
        XCTAssertEqual(StackSharing(given, StackOnline()).shared(stack("a", of: "list_1")), given)
        XCTAssertEqual(given.latest, 9)
    }
}
