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

    // MARK: - «Фраза вперёд» and «сыграл иначе» (2.0 stage 3)

    /// Bars 4–5, the next own phrase: the right hand's n9.
    private let next = ScoreSelection(onset: 2880, end: 4800, firstBar: 4, lastBar: 5, noteIds: ["n9"])

    func testMoveClosesTheNextPhraseAtOnceWithTheSameHandsAndNoSecondRead() async {
        let (notes, told) = await closed(.right)
        var reads = 0
        let read = read
        notes.read = {
            reads += 1
            return read
        }
        notes.show(.hand(right: false))
        let before = told()
        notes.move(to: next)
        XCTAssertEqual(notes.span, 2880..<4800)
        XCTAssertEqual(notes.hands, .right, "the same hands (brief 4.9.5)")
        XCTAssertEqual(notes.hidden, ["n9"], "with its hand at once: the piece's notes were read as the first phrase closed")
        XCTAssertEqual(notes.shown, [], "the hints drawn stay behind")
        XCTAssertEqual(told(), before + 1, "told once")
        for _ in 0..<20 { await Task.yield() }
        XCTAssertEqual(reads, 0)
    }

    func testMoveFromNotesOpenAfterATryHidesTheNextPhrase() async {
        let (notes, _) = await closed()
        notes.open()
        notes.move(to: next)
        XCTAssertFalse(notes.opened)
        XCTAssertEqual(notes.hidden, ["n9"])
    }

    func testMoveDoesNothingWhileNothingIsClosed() {
        let notes = ClosedNotes()
        notes.move(to: next)
        XCTAssertNil(notes.span)
    }

    func testABarIsMarkedPlayedDifferentlyOnlyWhileTheNotesAreOpenAfterATry() async {
        let (notes, told) = await closed()
        notes.toggleDiffers(2, in: 2...3)
        XCTAssertEqual(notes.differs, [], "hidden: nothing to compare with yet")
        notes.open()
        let before = told()
        notes.toggleDiffers(2, in: 2...3)
        notes.toggleDiffers(3, in: 2...3)
        notes.toggleDiffers(7, in: 2...3)
        XCTAssertEqual(notes.differs, [2, 3], "only the place's bars")
        XCTAssertEqual(told(), before + 2)
        notes.toggleDiffers(2, in: 2...3)
        XCTAssertEqual(notes.differs, [3], "a second touch takes the mark off")
    }

    func testTheMarksGoWithTheNextTryAndWithTheEnd() async {
        let (notes, _) = await closed()
        notes.open()
        notes.toggleDiffers(2, in: 2...3)
        notes.close(selection, hands: .both)
        XCTAssertEqual(notes.differs, [], "«Спрятать снова» (brief 6.8.8)")
        notes.open()
        notes.toggleDiffers(3, in: 2...3)
        notes.end()
        XCTAssertEqual(notes.differs, [])
    }

    func testThePageIsSentThePlacesBarsOnlyWhileTheNotesAreOpenAfterATry() async throws {
        let (notes, _) = await closed()
        let bars: [(bar: Int, tick: Double)] = [(2, 960), (3, 1920)]
        let spoken: (Int, Bool) -> String = { bar, on in "\(bar) \(on)" }
        XCTAssertEqual((notes.differsArgument(bars: bars, word: "иначе", spoken: spoken)["bars"] as? [[String: Any]])?.count, 0,
                       "hidden: no marks")
        notes.open()
        notes.toggleDiffers(3, in: 2...3)
        let argument = notes.differsArgument(bars: bars, word: "иначе", spoken: spoken)
        let sent = try XCTUnwrap(argument["bars"] as? [[String: Any]])
        XCTAssertEqual(sent.map { $0["bar"] as? Int }, [2, 3])
        XCTAssertEqual(sent.map { $0["on"] as? Bool }, [false, true])
        XCTAssertEqual(sent.map { $0["tick"] as? Double }, [960, 1920])
        XCTAssertEqual(sent.map { $0["label"] as? String }, ["2 false", "3 true"])
        XCTAssertEqual(argument["word"] as? String, "иначе")
    }

    // MARK: - What opens them on the screen
}
