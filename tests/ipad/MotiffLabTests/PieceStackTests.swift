import XCTest

@testable import MotiffLab

/// The rules of «Стопка» (brief 4.1.22; behavior.md, part 11), pure: the musician's order, a step taken back, what the
/// library's folder and a playlist change.
final class PieceStackTests: XCTestCase {
    private func item(_ id: String) -> PieceStack.Item { PieceStack.Item(id: id, file: id + ".motiff.json") }

    private func stack(_ ids: String, of playlist: String? = nil) -> PieceStack {
        ids.reduce(PieceStack()) { $0.putting(item(String($1))) }.saved(as: playlist)
    }

    private func order(_ stack: PieceStack) -> String { stack.ids.joined() }

    /// The library's folder with these pieces, each in the file named by its id.
    private func shelf(_ ids: String, unread: [String] = [], formerly: [String: [String]] = [:], onPlaylists: Set<String>? = []) -> PieceStack.Shelf {
        let pieces = ids.map { PieceStack.Shelf.Piece(file: "\($0).motiff.json", id: String($0), formerIds: formerly[String($0)] ?? []) }
        return PieceStack.Shelf(files: Set(pieces.map(\.file) + unread), pieces: pieces, onPlaylists: onPlaylists)
    }

    func testAPieceGoesAtTheEndOnceAndMoves() {
        XCTAssertEqual(order(stack("abca")), "abc", "each once, where it was")
        XCTAssertEqual(order(stack("abc").moving("c", before: "a")), "cab")
        XCTAssertEqual(order(stack("abc").moving("a", before: nil)), "bca")
        for (id, before) in [("a", "a"), ("a", "x"), ("x", "a")] {
            XCTAssertEqual(stack("abc").moving(id, before: before), stack("abc"), "\(id) before \(before)")
        }
    }

    /// A piece put back by an order that has it, the stack's before it was taken off or a playlist's, goes to its place there.
    func testAPiecePutBackByAnOrderGoesToItsPlace() {
        let shown = ["a", "b", "c", "d"]
        for (left, back, all) in [("acd", "b", "abcd"), ("bcd", "a", "abcd"), ("abc", "d", "abcd"), ("ad", "c", "acd"), ("d", "b", "bd"), ("ca", "b", "cab")] {
            XCTAssertEqual(order(stack(left).putting(item(back), inOrderOf: shown)), all)
        }
        XCTAssertEqual(order(stack("ab").putting(item("x"), inOrderOf: shown)), "abx", "one the order has not goes at the end")
    }

    func testAStepTakenBackIsExactlyWhatWasThere() {
        let before = stack("abc", of: "list_1")
        for after in [PieceStack(), stack("ac", of: "list_1"), stack("cba", of: "list_2"), stack("abcde")] {
            XCTAssertEqual(after.undoing(from: before, to: after), before)
        }
    }

    func testAStepTakenBackLaterKeepsWhatWasPutMeanwhile() {
        let before = stack("abc", of: "list_1")
        XCTAssertEqual(stack("x").undoing(from: before, to: PieceStack()), stack("abcx", of: "list_1"), "«Очистить»")
        XCTAssertEqual(order(stack("acx").undoing(from: before, to: stack("ac"))), "abcx", "a piece taken off")
        XCTAssertEqual(stack("deax", of: "list_2").undoing(from: before, to: stack("dea", of: "list_2")), stack("abcx", of: "list_1"), "«Заменить стопку»")
        XCTAssertEqual(stack("cbx", of: "list_2").undoing(from: before, to: stack("cb", of: "list_2")), stack("abcx", of: "list_1"), "in the order it had")
        XCTAssertEqual(order(stack("xab").undoing(from: before, to: stack("ab"))), "xabc", "what was put and moved since stays there")
        XCTAssertEqual(order(stack("xca").undoing(from: before, to: stack("ac"))), "xcab", "moved since: that order stays")
        XCTAssertEqual(stack("ac", of: "list_9").undoing(from: before, to: stack("ac", of: "list_1")), stack("abc", of: "list_9"), "saved meanwhile: it stays that playlist's")
    }

    func testAnEmptiedStackComesFromNoPlaylist() {
        XCTAssertEqual(stack("ab", of: "list_1").removing(["a", "b"]), PieceStack())
        XCTAssertEqual(stack("ab", of: "list_1").removing(["a"]), stack("b", of: "list_1"))
    }

    func testAJoinedStackHasEachPieceOnceAndIsNoPlaylists() {
        XCTAssertEqual(stack("abc", of: "list_1").joining(["c", "d", "a", "e"].map(item)), stack("abcde"))
    }

    func testAPieceWhoseFileHasGoneLeavesTheStack() {
        let three = stack("abc", of: "list_1")
        XCTAssertEqual(three.following(shelf("ac", onPlaylists: ["b"])), stack("ac", of: "list_1"))
        XCTAssertEqual(three.following(shelf("xy")), PieceStack())
        XCTAssertEqual(three.following(shelf("")), three, "a folder read empty may not have been readable")
        XCTAssertEqual(order(three.following(shelf("ac", unread: ["new.motiff.json"]))), "ac", "a file that cannot be read keeps no other's piece")
        let another = PieceStack.Shelf(files: ["b.motiff.json"], pieces: [.init(file: "b.motiff.json", id: "new")], onPlaylists: nil)
        XCTAssertEqual(stack("b").following(another), PieceStack(), "another piece under its file's name")
        XCTAssertEqual(three.following(shelf("ac", unread: ["b.motiff.json"])), three, "its file is there and cannot be read now")
    }

    func testAPieceIsFollowedUnderItsNewIdAndFile() {
        XCTAssertEqual(order(stack("abc").following(shelf("axc", formerly: ["x": ["b"]]))), "axc")
        XCTAssertEqual(order(stack("abx").following(shelf("ax", formerly: ["x": ["b"]]))), "ax", "once, at its first place")
        let renamed = PieceStack.Shelf(files: ["Other.motiff.json"], pieces: [.init(file: "Other.motiff.json", id: "a")], onPlaylists: [])
        XCTAssertEqual(stack("a").following(renamed).items, [PieceStack.Item(id: "a", file: "Other.motiff.json")])
    }

    /// A playlist's piece saved online only keeps its place, unseen, while some playlist holds it.
    func testAPieceNotOnThisIPadKeepsItsPlaceUntilItComesOrLeavesThePlaylists() {
        let away = PieceStack.of("list_1", [item("a"), PieceStack.Item(id: "b"), item("c")])
        XCTAssertEqual(away.following(shelf("ac", onPlaylists: ["b"])), away)
        XCTAssertEqual(away.following(shelf("ac", onPlaylists: nil)), away, "the playlists cannot be read")
        XCTAssertEqual(away.following(shelf("abc", onPlaylists: ["b"])), stack("abc", of: "list_1"))
        XCTAssertEqual(order(away.following(shelf("ac"))), "ac")
        var shared = shelf("a")
        shared.isShared = true
        XCTAssertEqual(away.following(shared).items, [item("a"), PieceStack.Item(id: "b"), PieceStack.Item(id: "c")], "shared with other iPads, each may be there")
    }

    func testAPlaylistIsComparedByThePiecesHereAndKeepsTheOthers() {
        let here: Set<String> = ["a", "b", "c", "d"]
        XCTAssertTrue(stack("ab").isSame(as: ["a", "x", "b"], here: here))
        XCTAssertFalse(stack("ab").isSame(as: ["b", "a"], here: here))
        XCTAssertFalse(stack("ab").isSame(as: ["a", "b", "c"], here: here))
        XCTAssertEqual(stack("dba").updating(["a", "x", "b", "c", "y"], here: here), ["d", "b", "y", "a", "x"], "after the piece they stood after")
    }

    func testTheStackIsReadAsItWasWritten() throws {
        let away = PieceStack.of("list_1", [item("a"), PieceStack.Item(id: "b")])
        XCTAssertEqual(try JSONDecoder().decode(PieceStack.self, from: JSONEncoder().encode(away)), away)
        XCTAssertEqual(try JSONDecoder().decode(PieceStack.self, from: Data(#"{"pieces":[]}"#.utf8)), PieceStack())
    }
}
