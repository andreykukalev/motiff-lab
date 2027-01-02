import Combine
import XCTest

@testable import MotiffLab

/// The musician's note in words that is open (NoteDesk; canvas B-67; behavior.md, 4.11.5; #1305) over music-core's marks of the example piece:
/// what its closing, its emptying, its deleting and the app's leaving do to the piece, and what the page is told to draw.
@MainActor
final class NoteDeskTests: XCTestCase {
    private let page = RecordingScorePage()
    /// The desk holds its marks weakly, the marks their score.
    private var score: ScoreController!
    private var told: [NoteDesk.Told] = []
    /// The signs the page was told last: number, whether open, and the id.
    private var signs: [[String: Any]] = []

    private var desk: NoteDesk { score.marksModel.desk }
    private var notes: [MarginNote] { score.marksModel.marks.notes }
    private let bar = 240.0..<960.0

    override func setUp() async throws {
        let example = try XCTUnwrap(OpenPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        addTeardownBlock { _ = MusicCore.close(piece: piece.id) }
        page.called = { [weak self] command, argument in
            guard command == .notes, let told = argument as? [String: Any] else { return }
            self?.signs = told["notes"] as? [[String: Any]] ?? []
        }
        score = ScoreController(mode: .select)
        score.scorePage = page
        score.show(piece)
        score.shown = true
        desk.tell = { [weak self] in self?.told.append($0) }
    }

    /// A note written over a bar and closed.
    private func written(_ words: String, over span: Range<Double>) async {
        desk.start(over: span)
        desk.write(words)
        desk.close()
        await desk.keepLast()
    }

    func testANoteIsKeptAsItIsClosedAndAnEmptyOneIsNone() async {
        desk.start(over: bar)
        await until(5) { self.signs.count == 1 }
        XCTAssertEqual(signs.first?["open"] as? Bool, true, "its sign stands while it is written")
        desk.write("  \n")
        desk.close()
        await desk.keepLast()
        XCTAssertEqual(notes, [])
        XCTAssertEqual(told, [], "an empty one is told of nothing")
        await written(" Мягче \n", over: bar)
        XCTAssertEqual(notes.map(\.text), ["Мягче"])
        XCTAssertEqual(notes.map(\.span), [bar])
        XCTAssertNil(desk.draft)
        XCTAssertNil(score.selectionModel.selection, "it chooses no place")
        await until(5) { self.signs.first?["open"] as? Bool == false }
        XCTAssertEqual(signs.first?["number"] as? Int, 1)
    }

    /// The app leaves with the note open: its words are in the piece, once, and what is typed after that changes it.
    func testTheAppsLeavingKeepsTheOpenNoteOnce() async {
        desk.start(over: bar)
        desk.write("Ля")
        async let first: Void = desk.keepLast()
        async let again: Void = desk.keepLast()
        _ = await (first, again)
        XCTAssertEqual(notes.map(\.text), ["Ля"])
        XCTAssertEqual(desk.draft?.id, notes.first?.id, "open as it was")
        desk.write("")
        await desk.keepLast()
        XCTAssertEqual(notes.map(\.text), ["Ля"], "one being rewritten does not go")
        desk.write("Ля в басу держать")
        desk.close()
        await desk.keepLast()
        XCTAssertEqual(notes.map(\.text), ["Ля в басу держать"])
    }

    func testAnEmptiedAndADeletedNoteComeBackWhereTheyWere() async throws {
        await written("Первая", over: bar)
        // Notes on one bar keep the order of the milliseconds they were written in, and no hand writes two in one.
        try await Task.sleep(for: .milliseconds(5))
        await written("Вторая", over: bar)
        let first = try XCTUnwrap(notes.first)
        desk.open(first.id)
        await until(5) { self.desk.draft != nil }
        XCTAssertEqual(desk.draft?.text, "Первая")
        desk.write("")
        desk.close()
        await desk.keepLast()
        XCTAssertEqual(notes.map(\.text), ["Вторая"])
        XCTAssertEqual(told, [.removed])
        desk.putBack()
        await desk.keepLast()
        XCTAssertEqual(notes.map(\.text), ["Первая", "Вторая"], "with its words and its number")
        desk.putBack()
        await desk.keepLast()
        XCTAssertEqual(notes.count, 2, "once")
        desk.start(over: bar)
        desk.write("Третья")
        desk.delete()
        await desk.keepLast()
        XCTAssertEqual(notes.count, 2)
        XCTAssertEqual(told, [.removed, .removed], "words not kept yet come back too")
        desk.putBack()
        await desk.keepLast()
        XCTAssertEqual(notes.map(\.text), ["Первая", "Вторая", "Третья"])
    }

    /// Another note's sign touched: this one is kept, and that one opens in its place, with no moment of none between them.
    func testAnotherNoteOpensInThisOnesPlace() async throws {
        await written("Первая", over: bar)
        let first = try XCTUnwrap(notes.first)
        var none = 0
        desk.start(over: 960..<1680)
        let watch = desk.$draft.dropFirst().sink { if $0 == nil { none += 1 } }
        desk.write("Вторая")
        desk.open(first.id)
        await until(5) { self.desk.draft?.id == first.id }
        XCTAssertEqual(desk.draft?.text, "Первая")
        XCTAssertEqual(notes.map(\.text), ["Первая", "Вторая"])
        XCTAssertEqual(none, 0)
        let open = desk.draft, asked = desk.asked
        desk.open(first.id)
        await desk.keepLast()
        XCTAssertEqual(desk.draft, open, "its own sign changes nothing")
        XCTAssertEqual(desk.asked, asked + 1, "but asks for its panel, put away or not")
        watch.cancel()
    }

    /// What is typed is in the piece soon after, with the note open still.
    func testTheWordsAreKeptSoonAfterTheyAreTyped() async {
        desk.start(over: bar)
        desk.write("Ля")
        var twice = 0
        let watch = score.marksModel.$marks.dropFirst().sink { if $0.numbered(with: self.desk.draft).count > 1 { twice += 1 } }
        await until(5) { self.notes.map(\.text) == ["Ля"] }
        XCTAssertEqual(twice, 0, "it never shows as two")
        watch.cancel()
        XCTAssertEqual(desk.draft?.text, "Ля")
    }

    /// Rubbed out slowly, what is kept meanwhile is a part; the whole comes back.
    func testANoteRubbedOutSlowlyComesBackWhole() async throws {
        await written("Левая тише", over: bar)
        desk.open(try XCTUnwrap(notes.first?.id))
        await until(5) { self.desk.draft != nil }
        desk.write("Левая")
        await until(5) { self.notes.map(\.text) == ["Левая"] }
        desk.write("")
        desk.close()
        await desk.keepLast()
        XCTAssertEqual(notes, [])
        desk.putBack()
        await desk.keepLast()
        XCTAssertEqual(notes.map(\.text), ["Левая тише"])
    }

    /// Spaces typed over a rubbed-out note are no words of its own.
    func testANoteRubbedOutThroughSpacesComesBackWhole() async throws {
        await written("Левая тише", over: bar)
        desk.open(try XCTUnwrap(notes.first?.id))
        await until(5) { self.desk.draft != nil }
        for typed in ["", " ", ""] { desk.write(typed) }
        desk.close()
        await desk.keepLast()
        XCTAssertEqual(notes, [])
        XCTAssertEqual(told, [.removed])
        desk.putBack()
        await desk.keepLast()
        XCTAssertEqual(notes.map(\.text), ["Левая тише"])
    }

    /// While the piece opens again (#1496) the open note is kept and closed, and nothing new is taken that would be in no file.
    func testNothingIsTakenWhileThePieceOpensAgain() async throws {
        desk.start(over: bar)
        desk.write("Первая")
        desk.rests(true)
        await desk.keepLast()
        XCTAssertEqual(notes.map(\.text), ["Первая"])
        desk.start(over: bar)
        desk.open(try XCTUnwrap(notes.first?.id))
        await desk.keepLast()
        XCTAssertNil(desk.draft)
        desk.rests(false)
        desk.start(over: bar)
        XCTAssertNotNil(desk.draft)
    }

    func testANoteOpenedShowsTheHiddenNotes() async {
        await hideInSettings("notes", of: score)
        desk.start(over: bar)
        XCTAssertFalse(score.marksModel.hiddenLayers.contains("notes"))
    }

    /// The bar the page finds under the tip; with none there is no note.
    func testThePalettesNoteIsOverTheBarUnderTheTip() async {
        await score.stylus.note(at: CGPoint(x: 10, y: 10))
        XCTAssertNil(desk.draft)
        page.answer = ["start": 240.0, "end": 960.0]
        await score.stylus.note(at: nil)
        XCTAssertEqual(desk.draft?.span, bar)
        XCTAssertNil(desk.draft?.id)
    }
}
