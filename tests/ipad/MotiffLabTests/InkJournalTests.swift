import XCTest

@testable import MotiffLab

/// InkJournal and what of a kept history still fits the piece (`InkHistory.fitting`): #1300, the stylus's steps on the iPad while
/// the piece is open.
@MainActor
final class InkJournalTests: XCTestCase {
    private var file: URL!

    override func setUp() async throws {
        file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)/steps.jsonl")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
    }

    private func stroke(_ id: String) -> InkStep {
        InkStep(added: [id], strokes: [["id": id, "bar": 960]])
    }

    /// A journal opened, with the lines written to the disk.
    private func write(_ lines: [InkJournal.Line]) async {
        let journal = InkJournal(piece: "p", file: file)
        _ = await journal.open(with: [])
        lines.forEach(journal.add)
        await journal.settled()
    }

    func testTheStepsComeBackAsTheyWereLeft() async {
        await write([.step(stroke("a")), .step(stroke("b")), .step(stroke("c")), .back, .back, .again])
        let again = InkJournal(piece: "p", file: file)
        let history = await again.open(with: ["a", "b"])
        XCTAssertEqual(history.done.map(\.added), [["a"], ["b"]])
        XCTAssertEqual(history.undone.map(\.added), [["c"]])
        XCTAssertEqual(history.done.first?.tick, 960)
        await again.settled()
        let third = await InkJournal(piece: "p", file: file).open(with: ["a", "b"])
        XCTAssertEqual(third.undone.map(\.added), [["c"]], "opened again from what the opening wrote")
    }

    func testALabelLedIsAStepThatComesBackToo() async throws {
        func entry(_ onset: Int, sign: [String: Int]? = nil) throws -> PlaceLabelEntry {
            var fields: [String: Any] = ["onset": onset, "end": onset + 1440, "name": "трель", "at": "2026-12-30T09:00:00Z"]
            fields["sign"] = sign
            return try XCTUnwrap(PlaceLabelEntry(fields))
        }
        let stays = try entry(9600)
        let step = LabelStep(from: [try entry(240), stays], to: [stays, try entry(3120, sign: ["tick": 3300, "above": 200])])
        XCTAssertEqual(step.taken, [try entry(240)])
        await write([.step(stroke("a")), .step(InkStep(labels: step)), .back])
        let history = await InkJournal(piece: "p", file: file).open(with: ["a"])
        XCTAssertEqual(history.done.map(\.added), [["a"]])
        XCTAssertEqual(history.undone.map(\.labels), [step])
        XCTAssertEqual(history.undone.first?.tick, 3120)
        XCTAssertNil(history.done.first?.labels)
    }

    func testAFillIsAStepThatComesBackToo() async {
        let laid = Recolouring(taken: [Recolouring.Highlight(onset: 0, end: 960, colour: "blue", notes: ["n1"])],
                               laid: [Recolouring.Highlight(onset: 0, end: 1920, colour: "pink")])
        await write([.step(InkStep(colouring: laid)), .step(stroke("a")), .back, .back])
        let history = await InkJournal(piece: "p", file: file).open(with: [])
        XCTAssertEqual(history.undone.map(\.colouring), [Recolouring(), laid])
        XCTAssertEqual(history.undone.last?.kind, .fill)
    }

    func testAnotherPiecesStepsAreNotItsOwn() async {
        await write([.step(stroke("a"))])
        let other = await InkJournal(piece: "q", file: file).open(with: ["a"])
        XCTAssertFalse(other.canUndo)
    }

    func testAnUnreadableLineLosesItselfAlone() {
        let text = "{\"piece\":\"p\"}\n{\"added\":[\"a\"],\"strokes\":[],\"removed\":[]}\n{\"added\":[\"b"
        XCTAssertEqual(InkJournal.history(text, of: "p").done.map(\.added), [["a"]])
    }

    /// The app was closed after a step's line and before the piece's file, or the other way round.
    func testAStepThePieceDoesNotShowIsLeftOut() {
        var history = InkHistory()
        history.record(stroke("a"))
        history.record(stroke("lost"))
        history.record(InkStep(removed: [["id": "old"]]))
        var taken = history
        _ = taken.undo()
        XCTAssertEqual(taken.fitting(["a", "lost"]).done.count, 3, "taken back on the disk alone: it is there to take back again")
        XCTAssertFalse(taken.fitting(["a", "lost"]).canRedo)
        XCTAssertTrue(taken.fitting(["a", "lost", "old"]).canRedo)
        let fits = history.fitting(["a"])
        XCTAssertEqual(fits.done.map(\.added), [["a"], []])
        XCTAssertTrue(history.fitting(["a", "old"]).done.allSatisfy { !$0.added.isEmpty }, "the eraser's step whose mark is there still")
    }

    func testAPieceLeftAndTheOneOpenedAfterItDoNotTouchEachOthersSteps() async {
        let first = InkJournal(piece: "p", file: file), second = InkJournal(piece: "q", file: file)
        _ = await first.open(with: [])
        _ = await second.open(with: [])
        second.add(.step(stroke("b")))
        first.add(.step(stroke("a")))
        await second.settled()
        let history = await InkJournal(piece: "q", file: file).open(with: ["a", "b"])
        XCTAssertEqual(history.done.map(\.added), [["b"]])
    }

    /// The piece left: its steps go, and a line of its screen that comes late writes nothing back.
    func testTheStepsOfAPieceLeftAreForgotten() async {
        let journal = InkJournal(piece: "p", file: file)
        _ = await journal.open(with: [])
        journal.add(.step(stroke("a")))
        await journal.settled()
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
        InkJournal.forget([file])
        journal.add(.step(stroke("late")))
        await journal.settled()
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        let history = await InkJournal(piece: "p", file: file).open(with: ["a", "late"])
        XCTAssertFalse(history.canUndo)
    }
}
