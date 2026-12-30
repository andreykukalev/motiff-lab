import XCTest

@testable import MotiffLab

/// FingerChanges: the musician's own digits, set one after another and taken back by their own «Отменить» alone, never by the
/// stylus's «назад».
@MainActor
final class FingerChangesTests: XCTestCase {
    /// The fingers as the marks have them.
    @MainActor
    private final class Marks: FingerScore {
        var ownFingers: [String: Int]
        private(set) var made: [FingerChange] = []
        /// Whether music-core takes a change; not on a piece opened only to read.
        var takes = true

        init(_ fingers: [String: Int] = [:]) {
            ownFingers = fingers
        }

        func changeFingers(_ change: FingerChange) async {
            made.append(change)
            guard takes else { return }
            for note in change.notes { ownFingers[note] = change.after[note] }
        }
    }

    private let changes = FingerChanges()

    /// The change as it was made; nil when it would change nothing.
    private func set(_ wanted: [String: Int?], on marks: Marks) async -> FingerChange? {
        await withCheckedContinuation { made in
            changes.set(FingerChange(setting: wanted, from: [:]), on: marks) { made.resume(returning: $0) }
        }
    }

    func testAChangeIsMadeAndTakenBackWhole() async {
        let marks = Marks(["n_2": 2, "n_3": 4, "n_9": 5])
        let same = await set(["n_9": 5], on: marks)
        XCTAssertNil(same, "the same finger is no change")
        let change = await set(["n_1": 3, "n_2": 1, "n_3": nil], on: marks)
        XCTAssertEqual(change?.removed, ["n_3"])
        XCTAssertEqual(change?.set, [FingerPick(noteId: "n_1", finger: 3), FingerPick(noteId: "n_2", finger: 1)])
        XCTAssertEqual(marks.ownFingers, ["n_1": 3, "n_2": 1, "n_9": 5])
        changes.takeBack(change ?? FingerChange(), on: marks)
        _ = await set([:], on: marks)
        XCTAssertEqual(marks.ownFingers, ["n_2": 2, "n_3": 4, "n_9": 5], "n_1 had no finger before")
    }

    /// Two picks on the pad in quick succession: each is made against the fingers the one before left, not those of the tap
    /// (E-fingering-9).
    func testQuickChangesAreMadeAgainstWhatTheOneBeforeLeft() async {
        let marks = Marks()
        changes.set(FingerChange(setting: ["n_1": 3], from: [:]), on: marks) { _ in }
        let second = await set(["n_1": 4], on: marks)
        XCTAssertEqual(second?.before, ["n_1": 3])
        XCTAssertEqual(marks.ownFingers, ["n_1": 4])
    }

    /// «Оставлено» is not said of digits music-core did not take (E-later-3).
    func testAChangeNotTakenIsToldAsNone() async {
        let marks = Marks(["n_1": 2])
        marks.takes = false
        let refused = await set(["n_1": 3], on: marks)
        XCTAssertNil(refused)
        XCTAssertEqual(marks.made.count, 1, "asked")
    }

    func testAChangeIsTakenBackOnlyWhileItsNotesHaveIt() async {
        let marks = Marks()
        let kept = await set(["n_1": 3], on: marks)
        _ = await set(["n_2": 4], on: marks)
        changes.takeBack(kept ?? FingerChange(), on: marks)
        _ = await set([:], on: marks)
        XCTAssertEqual(marks.ownFingers, ["n_2": 4], "another note's digit since is no matter")
        let other = await set(["n_2": 1], on: marks)
        _ = await set(["n_2": 5], on: marks)
        changes.takeBack(other ?? FingerChange(), on: marks)
        _ = await set([:], on: marks)
        XCTAssertEqual(marks.ownFingers, ["n_2": 5], "that note has a newer one")
    }
}
