import XCTest

@testable import MotiffLab

/// What the next question is about (brief 4.14.10; canvas NT-14, NT-15; #1450): the places attached to it, or the whole piece.
final class AssistantPlacesTests: XCTestCase {
    private let first = 0.0..<1920.0
    private let second = 1920.0..<3840.0
    private let third = 3840.0..<5760.0

    func testAConversationBeginsWithTheChosenPlaceOrTheWholePiece() {
        XCTAssertEqual(AssistantPlaces.beginning(with: first).attached, [first])
        XCTAssertEqual(AssistantPlaces.beginning(with: nil).attached, [], "the whole piece")
    }

    /// Acceptance test of #1450, 1 to 3.
    func testOnePlaceGivesWayToTheNextChosenAndASetStays() {
        var places = AssistantPlaces.beginning(with: first)
        places.chosen(second)
        XCTAssertEqual(places.attached, [second])
        places.add(first)
        places.chosen(third)
        XCTAssertEqual(places.attached, [second, first], "a set of two is the musician's alone")
        places.chosen(nil)
        XCTAssertEqual(places.attached, [second, first])
        places.remove(second)
        XCTAssertEqual(places.attached, [first], "still theirs, though it is not chosen in the notes")
        places.remove(first)
        XCTAssertEqual(places.attached, [], "the whole piece")
    }

    func testAPlaceTakenOffInTheNotesLeavesTheQuestionAboutThePiece() {
        var places = AssistantPlaces.beginning(with: first)
        places.chosen(nil)
        XCTAssertEqual(places.attached, [])
        places = .beginning(with: first)
        places.add(second)
        places.remove(first)
        places.chosen(nil)
        XCTAssertEqual(places.attached, [second], "it was not the one taken off")
    }

    func testTheWholePieceStandsInTheirSteadUntilAnotherPlaceIsChosen() {
        var places = AssistantPlaces.beginning(with: first)
        places.add(second)
        places.whole()
        XCTAssertEqual(places.attached, [])
        places.chosen(first)
        XCTAssertEqual(places.attached, [], "the same place stands in the notes")
        places.chosen(third)
        XCTAssertEqual(places.attached, [third])
        places.whole()
        places.marked(third)
        XCTAssertEqual(places.attached, [third], "touched again in the notes, the way back to it")
    }

    func testAPlaceIsAttachedOnce() {
        var places = AssistantPlaces.beginning(with: first)
        places.add(first)
        XCTAssertEqual(places.attached, [first])
    }

    /// «Отметить в нотах»: the next place chosen is attached beside the others, the one chosen already too; nothing else is.
    func testAPlaceIsMarkedInTheNotes() {
        var places = AssistantPlaces.beginning(with: first)
        places.marked(second)
        XCTAssertEqual(places.attached, [first], "nothing was asked for")
        places.mark(true)
        places.chosen(second)
        XCTAssertEqual(places.attached, [first], "not in the first one's stead")
        places.marked(second)
        XCTAssertEqual(places.attached, [first, second])
        XCTAssertFalse(places.marking)

        places.remove(second)
        places.mark(true)
        places.marked(second)
        XCTAssertEqual(places.attached, [first, second], "chosen in the notes all along")
        places.mark(true)
        places.mark(false)
        places.marked(third)
        XCTAssertEqual(places.attached, [first, second], "no longer waited for")
    }
}
