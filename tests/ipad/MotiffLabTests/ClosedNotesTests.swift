import XCTest
@testable import MotiffLab

/// Closed notes (v1.18 «Сначала сам», `Workspace/ClosedNotes.swift`): the one owner of which of the selection's notes are
/// closed; one hand as music-core's hands say (`PlayerHands`), the hints putting back given notes or a hand, the roll's own
/// hint, «Открыть ноты» and `end`; what the page is sent, and the roll's answer without the closed notes. What opens them
/// (E-closed-12): the workspace's reactions here, concert mode in ConcertModeTests, another key in KeyViewTests.
@MainActor
final class ClosedNotesTests: XCTestCase {
    /// Bars 2–3 of a piece: the right hand's n1, n2, the left hand's n3, a note with no hand n4, and n0 held in from before.
    private let selection = ScoreSelection(onset: 960, end: 2400, firstBar: 2, lastBar: 3, noteIds: ["n0", "n1", "n2", "n3", "n4"])
    private let read: [ClosedNotes.Note] = [
        .init(id: "n0", onset: 480, right: true), .init(id: "n1", onset: 960, right: true), .init(id: "n2", onset: 1440, right: true),
        .init(id: "n3", onset: 960, right: false), .init(id: "n4", onset: 1920, right: nil), .init(id: "n9", onset: 3000, right: true),
    ]

    /// Closed notes whose hands were read, and how many times the page and the roll were told.
    private func closed(_ hands: PlayerHands = .both) async -> (ClosedNotes, () -> Int) {
        let notes = ClosedNotes()
        var told = 0
        let read = read
        notes.read = { read }
        notes.changed = { told += 1 }
        notes.close(selection, hands: hands)
        for _ in 0..<20 where notes.notes.count == selection.noteIds.count { await Task.yield() }
        return (notes, { told })
    }

    func testTheSelectionsNotesThatStartInItCloseAtOnceAndOnceTheirHandsAreRead() async {
        let notes = ClosedNotes()
        notes.close(selection, hands: .both)
        XCTAssertEqual(notes.hidden, Set(selection.noteIds), "before music-core answers: the selection's notes, so nothing shows a frame")
        let (read, told) = await closed()
        XCTAssertEqual(read.hidden, ["n1", "n2", "n3", "n4"], "n0 started before the stretch (E-closed-4); n9 is not the selection's")
        XCTAssertEqual(read.span, 960..<2400)
        XCTAssertTrue(read.handsOffered)
        XCTAssertEqual(told(), 2, "closed, then read")
    }

    func testOneHandClosedIsTheHandItPlaysWith() async {
        let (notes, _) = await closed(.right)
        XCTAssertEqual(notes.hidden, ["n1", "n2"], "a note with no hand is in neither (as «▶ Правая» plays)")
        notes.setHands(.left)
        XCTAssertEqual(notes.hidden, ["n3"])
    }

    func testNoChoiceOfHandsWhereTheNotesCarryOne() async {
        let notes = ClosedNotes()
        let read = read.filter { $0.right != false }
        notes.read = { read }
        notes.close(selection, hands: .both)
        for _ in 0..<20 where notes.notes.count == selection.noteIds.count { await Task.yield() }
        XCTAssertFalse(notes.handsOffered)
        XCTAssertFalse(ClosedNotes().handsOffered, "nothing closed")
    }

    func testHintsPutBackNotesAHandAndTheRoll() async {
        let (notes, _) = await closed()
        notes.show(.notes(["n1"]))
        notes.show(.hand(right: false))
        XCTAssertEqual(notes.hidden, ["n2", "n4"])
        XCTAssertEqual(notes.hiddenOnRoll, ["n2", "n4"], "the roll empty where the page is")
        notes.show(.roll)
        XCTAssertEqual(notes.hiddenOnRoll, [], "«В ролле»")
        XCTAssertEqual(notes.hidden, ["n2", "n4"], "the page still closed")
    }

    func testOpenShowsEverythingAndCloseAgainTakesTheHintsBack() async {
        let (notes, _) = await closed()
        notes.show(.roll)
        notes.open()
        XCTAssertTrue(notes.opened)
        XCTAssertEqual(notes.hidden, [])
        XCTAssertEqual(notes.pageArgument(label: "")["notes"] as? [String], [])
        XCTAssertEqual(notes.span, 960..<2400, "kept for «Закрыть снова»")
        notes.close(selection, hands: .both)
        XCTAssertFalse(notes.opened)
        XCTAssertEqual(notes.shown, [])
    }

    func testEndForgetsEverythingAndAReadThatComesBackAfterItChangesNothing() async {
        let notes = ClosedNotes()
        let read = read
        notes.read = { read }
        notes.close(selection, hands: .both)
        notes.end()
        for _ in 0..<20 { await Task.yield() }
        XCTAssertNil(notes.span)
        XCTAssertEqual(notes.notes, [])
        XCTAssertEqual(notes.hidden, [])
        notes.show(.roll)
        XCTAssertEqual(notes.shown, [], "no hint while nothing is closed")
    }

    func testThePageIsSentTheNotesHiddenSortedWithTheStretchAndTheLabel() async {
        let (notes, _) = await closed()
        let argument = notes.pageArgument(label: "Ноты закрыты")
        XCTAssertEqual(argument["notes"] as? [String], ["n1", "n2", "n3", "n4"])
        XCTAssertEqual(argument["start"] as? Double, 960)
        XCTAssertEqual(argument["end"] as? Double, 2400)
        XCTAssertEqual(argument["label"] as? String, "Ноты закрыты")
    }

    func testTheRollAnswerWithoutTheClosedNotesKeepsEveryOtherNoteWithItsNames() throws {
        let names = RollAnswer.Names(notes: ["E5", "D♯5", "A2"], keyTicks: [0], rows: [], short: ["E", "D♯", "A"], shortRows: [], octaves: [], voices: [])
        let notes = [0, 240, 76, 0, 1, 2, 0, 240, 240, 75, 0, 1, 2, 0, 480, 240, 45, 0, 5, 1, 0]
        let roll = RollAnswer(ids: ["n1", "n2", "n3"], notes: notes, bars: [0, 960, 240, 1], end: 960, names: names)
        let open = roll.without(["n2"])
        XCTAssertEqual(open.ids, ["n1", "n3"])
        XCTAssertEqual(open.notes, [0, 240, 76, 0, 1, 2, 0, 480, 240, 45, 0, 5, 1, 0])
        XCTAssertEqual(open.names.notes, ["E5", "A2"])
        XCTAssertEqual(open.names.short, ["E", "A"])
        XCTAssertEqual(roll.without([]).ids, roll.ids)
        XCTAssertEqual(ClosedNotes.Note.all(in: roll).map(\.right), [true, true, false], "hand 2 the right, 1 the left")
        XCTAssertEqual(ClosedNotes.Note.all(in: roll).map(\.onset), [0, 240, 480])
    }

    // MARK: - What opens them on the screen

    /// Closed notes (v1.18, E-closed-12) belong to the selection and the view they were closed on: another selection or
    /// none, the guitar version and a view shown over the piece each open them; the piece itself shown again does not.
    func testClosedNotesOpenWithAnotherSelectionOrView() {
        let workspace = ScoreWorkspace(piece: OpenPiece(id: 7, title: "Nocturne", pages: [], timemap: ""))
        let opening: [(String, () -> Void)] = [
            ("another selection", { workspace.selectionChanged(ScoreSelection(onset: 0, end: 3840, firstBar: 1, lastBar: 2)) }),
            ("no selection", { workspace.selectionChanged(nil) }),
            ("the guitar version", { workspace.guitarShownChanged(true, dark: false) }),
            ("a view shown over the piece", { workspace.viewShownOver(.init(piece: workspace.piece, pdf: false)) }),
        ]
        for (what, open) in opening {
            workspace.closedNotes.close(selection, hands: .both)
            XCTAssertNotNil(workspace.closedNotes.span, "closed before \(what)")
            open()
            XCTAssertNil(workspace.closedNotes.span, "\(what) opens them")
        }
        workspace.closedNotes.close(selection, hands: .both)
        workspace.viewShownOver(nil)
        XCTAssertNotNil(workspace.closedNotes.span, "the piece itself shown again keeps them")
    }

    /// Closed notes (v1.18, E-closed-12) go with the screen: open and forgotten, never kept.
    func testTheScreenGoingOpensClosedNotes() async {
        let workspace = ScoreWorkspace(piece: OpenPiece(id: 9_000_003, title: "Nocturne", pages: [], timemap: ""))
        await ClosedPieces.close(workspace.piece.id)
        workspace.closedNotes.close(ScoreSelection(onset: 0, end: 1920, firstBar: 1, lastBar: 1, noteIds: ["n1"]), hands: .right)
        workspace.disappeared()
        XCTAssertNil(workspace.closedNotes.span)
        XCTAssertEqual(workspace.closedNotes.hands, .both)
    }
}
