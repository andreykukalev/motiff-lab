import XCTest

@testable import MotiffLab

/// «Править ноты руками» (canvas B-31; brief 4.10.6): what music-core answers of a try's notes changed by hand, where a note may be put, and the words.
@MainActor
final class PolkaTryNotesTests: XCTestCase {
    private typealias Placed = RollAnswer.Placed

    func testWhatWasChangedComesWithWhatWasWritten() throws {
        let text = try FacadeAnswerFixturesTests.answers("drafts.tries")[11].text
        let answer = try XCTUnwrap(FacadeAnswer.decode(DraftTryNotesAnswer.self, text, of: "drafts.tryNotes"))
        XCTAssertNil(answer.reason)
        XCTAssertEqual(answer.changed, [.init(id: "n_0003", element: "n_0003", removed: false, was: .init(pitch: 88, onset: 0, length: 120, name: "E"))])
        XCTAssertTrue(answer.undo)
        XCTAssertTrue(answer.redo)
    }

    func testANoteStaysOnThePianoAndInTheMusic() {
        let note = Placed(id: "a", pitch: 108, onset: 0, length: 120)
        XCTAssertNil(note.moved(pitch: 1, in: 960), "no key higher")
        XCTAssertNil(note.moved(onset: -120, in: 960))
        XCTAssertNil(note.moved(length: -120, in: 960), "a note lasts")
        XCTAssertEqual(note.moved(pitch: -1, onset: 120, length: 120, in: 960), Placed(id: "a", pitch: 107, onset: 120, length: 240))
        XCTAssertNil(Placed(id: "a", pitch: 60, onset: 840, length: 120).moved(onset: 120, in: 960))
        XCTAssertNotNil(Placed(id: "a", pitch: 60, onset: 840, length: 240).moved(pitch: 1, in: 960), "one that sounds past the end already still goes to another key")
    }

    func testALengthIsAShareOfAWholeNote() {
        let values = [120, 720, 160, 1920, 3840].map { Placed(id: "a", pitch: 60, onset: 0, length: $0).value }
        XCTAssertEqual(values, ["1/16", "3/8", "1/12", "1", "2"])
    }

    func testTheNotesGoFromTheFirstAndLowestAndANoteOnAnotherKeyHasItsName() {
        var keys = [String](repeating: "", count: 128)
        keys[62] = "D"
        let names = RollAnswer.Names(notes: ["E4", "C4"], keyTicks: [0], rows: [keys], short: ["E", "C"], shortRows: [keys], octaves: [], voices: [])
        let roll = RollAnswer(ids: ["b", "a"], notes: [0, 240, 64, 0, 0, 0, 1, 0, 240, 60, 0, 0, 0, 1], bars: [0, 720, 0, 1], end: 720, names: names)
        XCTAssertEqual(roll.placed.map(\.id), ["a", "b"])
        XCTAssertEqual(roll.name(of: roll.placed[0]), "C")
        XCTAssertEqual(roll.name(of: Placed(id: "a", pitch: 62, onset: 0, length: 240)), "D")
    }

    func testOnlyTheNotesTurnedToAfterTheLastAnswerHaveEveryChange() {
        var coming = PolkaTryNotesComing(turned: 1)
        XCTAssertFalse(coming.came(with: 0), "two rows in turn still sound, the try alone is on its way")
        XCTAssertTrue(coming.came(with: 1))
        coming.sent()
        coming.sent()
        coming.answered("a", rings: true, turned: 1)
        XCTAssertFalse(coming.came(with: 2), "the second is not answered")
        coming.answered("b", rings: true, turned: 2)
        XCTAssertFalse(coming.came(with: 2), "the first one's notes")
        XCTAssertTrue(coming.came(with: 3))
        XCTAssertEqual(coming.note, "b")
        coming.picked()
        XCTAssertNil(coming.note)
        XCTAssertFalse(coming.rings, "another note chosen meanwhile stays chosen, and nothing is heard")
        coming.sent()
        coming.refused()
        XCTAssertTrue(coming.came(with: 3), "one refused changes nothing")
    }

    func testEveryStepHasItsWords() {
        for language in ["ru", "en"] {
            let text = UIText(language: language)
            for key in RollStep.allCases.map({ "polkaDraft.notes.step.\($0)" }) { XCTAssertNotEqual(text[key], key, language) }
        }
    }
}
