import Combine
import XCTest
@testable import MotiffLab

/// The cards of «Инструменты» (canvas TL-01, IN-02, IN-29, IN-32): their one order for every piece, which of them are open, a card
/// on its way by its grip, where the list comes open and why a tool waits.
@MainActor
final class PolkaToolCardsTests: XCTestCase {
    // MARK: - The order

    func testTheOrderIsKeptOnThisIPadForEveryPiece() throws {
        let store = try XCTUnwrap(UserDefaults(suiteName: "PolkaToolCardsTests"))
        store.removePersistentDomain(forName: "PolkaToolCardsTests")
        let order = PolkaToolOrder(store: store)
        XCTAssertEqual(order.tools, [.falling, .hide, .takes, .rhythm, .chords, .harmony, .reading, .draft, .naming], "as on the canvas")
        let own: [PolkaTool] = [.reading, .draft, .naming, .falling, .hide, .takes, .rhythm, .chords, .harmony]
        order.keep(own)
        XCTAssertEqual(PolkaToolOrder(store: store).tools, own)
    }

    func testAnOrderOfAnotherVersionLosesNoTool() {
        XCTAssertEqual(PolkaToolOrder.read(["chords", "beats", "chords", "takes"]), [.falling, .hide, .chords, .harmony, .reading, .draft, .naming, .takes, .rhythm])
        XCTAssertEqual(PolkaToolOrder.read(["beats"]), PolkaTool.allCases)
    }

    func testAStepMovesACardOnePlaceAndNotPastTheEnds() {
        XCTAssertEqual(PolkaToolOrder.moved(.hide, by: -1, in: [.falling, .hide, .takes]), [.hide, .falling, .takes])
        XCTAssertEqual(PolkaToolOrder.moved(.hide, by: 1, in: [.falling, .hide, .takes]), [.falling, .takes, .hide])
        XCTAssertNil(PolkaToolOrder.moved(.falling, by: -1, in: [.falling, .hide, .takes]))
        XCTAssertNil(PolkaToolOrder.moved(.takes, by: 1, in: [.falling, .hide, .takes]))
    }

    // MARK: - What is open

    func testSeveralCardsAreOpenAndATouchFoldsOne() {
        let cards = PolkaToolCards()
        cards.press(.rhythm)
        cards.press(.reading)
        XCTAssertEqual(cards.expanded, [.rhythm, .reading])
        cards.press(.rhythm)
        XCTAssertEqual(cards.expanded, [.reading])
    }

    func testACardThatActsIsOpenAndFoldsAsItsToolIsTurnedOff() {
        let cards = PolkaToolCards(), acts = CurrentValueSubject<Bool, Never>(false)
        cards.follow(.chords, acts.eraseToAnyPublisher())
        cards.press(.chords)
        acts.send(true)
        cards.press(.chords)
        XCTAssertEqual(cards.acting, [.chords])
        XCTAssertEqual(cards.expanded, [.chords], "a touch folds no card that acts")
        acts.send(false)
        XCTAssertTrue(cards.expanded.isEmpty)
    }

    /// The panel closed, the count over the notes needs no line of them, the rhythm that sounds alone does (E-where-9).
    func testWithThePanelClosedOnlyTheRhythmThatSoundsNeedsALine() {
        XCTAssertTrue(PolkaToolsCardsFollow.needing(with: nil, about: [.rhythm], rhythmSounds: false).isEmpty)
        XCTAssertEqual(PolkaToolsCardsFollow.needing(with: nil, about: [], rhythmSounds: true), [.rhythm])
        XCTAssertEqual(PolkaToolsCardsFollow.needing(with: .playNow, about: [], rhythmSounds: false), [.chords], "«Сыграть сразу» takes the line too")
        XCTAssertEqual(PolkaToolsCardsFollow.needing(with: .harmony, about: [.rhythm], rhythmSounds: false), [.harmony])
        XCTAssertEqual(PolkaToolsCardsFollow.needing(with: .tools, about: [.rhythm], rhythmSounds: false), [.rhythm])
        XCTAssertEqual(PolkaToolsCardsFollow.needing(with: .rhythmFacts, about: [.draft], rhythmSounds: false), [.rhythm], "the cards are not seen")
    }

    func testTheTakesStayOpenAfterATake() {
        let cards = PolkaToolCards(), acts = CurrentValueSubject<Bool, Never>(true)
        cards.follow(.takes, acts.eraseToAnyPublisher())
        acts.send(false)
        XCTAssertEqual(cards.expanded, [.takes], "with the take just made")
        XCTAssertTrue(cards.acting.isEmpty)
    }

    func testOnlyAnOpenToolThatWorksInAPlaceTakesTheLine() {
        let cards = PolkaToolCards()
        XCTAssertTrue(cards.aboutPlace.isEmpty)
        cards.press(.reading)
        XCTAssertTrue(cards.aboutPlace.isEmpty, "the names are of the whole piece")
        cards.help = .fingers
        XCTAssertTrue(cards.aboutPlace.isEmpty, "the fingers too, with no place chosen")
        cards.help = .signs
        XCTAssertEqual(cards.aboutPlace, [.reading])
        cards.press(.chords)
        XCTAssertEqual(cards.aboutPlace, [.reading, .chords])
        cards.press(.takes)
        XCTAssertEqual(cards.aboutPlace, [.reading, .chords], "a take with no place goes from the cursor to «Стоп»")
        cards.press(.draft)
        cards.press(.naming)
        XCTAssertEqual(cards.aboutPlace, [.reading, .chords, .draft, .naming], "what unfolds here is taken or named there")
    }

    func testACardAskedForOpensAndIsBroughtIntoViewOnce() {
        let cards = PolkaToolCards()
        cards.show(.takes)
        XCTAssertEqual(cards.expanded, [.takes])
        XCTAssertEqual(cards.wanted, .takes)
        cards.shown()
        XCTAssertNil(cards.wanted)
    }

    func testTheToolsOpenOnThePartOfTheHelpInTheNotes() {
        let reading = ReadingHelpModel()
        XCTAssertNil(reading.inNotes)
        reading.turnNames(true)
        _ = reading.turn(to: .signs)
        XCTAssertNil(reading.inNotes, "the signs are looked at")
        _ = reading.turn(to: nil)
        XCTAssertEqual(reading.inNotes, .names, "the tools closed, the names are back")
        reading.turnFingers(true)
        _ = reading.turn(to: .fingers)
        _ = reading.turn(to: nil)
        XCTAssertEqual(reading.inNotes, .fingers)
    }

    // MARK: - On its way

    private let three: [PolkaTool] = [.falling, .hide, .takes]
    private let heights: [PolkaTool: CGFloat] = [.falling: 54, .hide: 200, .takes: 60]

    func testTheOthersMakeRoomPastTheirMiddleAndGoBack() throws {
        var drag = try XCTUnwrap(PolkaRowDrag(PolkaTool.falling, in: three, heights: heights, gap: PolkaToolMeasure.gap, finger: 20))
        drag.move(to: 120)
        XCTAssertEqual(drag.order, three, "its foot is over the upper half of the next card")
        XCTAssertEqual(drag.shift(of: .falling), 100, "it goes with the finger")
        drag.move(to: 140)
        XCTAssertEqual(drag.order, [.hide, .falling, .takes])
        XCTAssertEqual(drag.shift(of: .hide), -(54 + PolkaToolMeasure.gap), "the next card takes its place")
        XCTAssertEqual(drag.shift(of: .takes), 0)
        XCTAssertEqual(drag.waiting, 200 + PolkaToolMeasure.gap)
        drag.move(to: 139)
        XCTAssertEqual(drag.order, [.hide, .falling, .takes], "no way back and forth at the edge")
        drag.move(to: 20)
        XCTAssertEqual(drag.order, three)
        XCTAssertEqual(drag.shift(of: .falling), 0)
    }

    func testAQuickPullPassesSeveralCards() throws {
        var drag = try XCTUnwrap(PolkaRowDrag(PolkaTool.falling, in: three, heights: heights, gap: PolkaToolMeasure.gap, finger: 0))
        drag.move(to: 2_000)
        XCTAssertEqual(drag.order, [.hide, .takes, .falling])
        drag.move(to: -2_000)
        XCTAssertEqual(drag.order, three)
    }

    func testACardIsNotTakenBeforeTheListIsLaidOut() {
        XCTAssertNil(PolkaRowDrag(PolkaTool.falling, in: three, heights: [.falling: 54], finger: 0))
    }

    func testTheListGoesOnOnlyTowardsTheEdgeTheCardIsPulledTo() {
        func step(_ finger: CGFloat, _ way: CGFloat, _ time: Double = 0.1) -> CGFloat { PolkaGripScroll.step(finger: finger, way: way, seen: 100...600, time: time) }
        XCTAssertEqual(step(590, 0), 0, "a grip touched at the foot and not pulled moves nothing")
        XCTAssertEqual(step(590, -20), 0, "pulled away from the foot")
        XCTAssertEqual(step(590, 20), PolkaToolMeasure.scrollSpeed / 10, accuracy: 0.001)
        XCTAssertEqual(step(110, -20), -PolkaToolMeasure.scrollSpeed / 10, accuracy: 0.001)
        XCTAssertEqual(step(590, 20, 0.05), PolkaToolMeasure.scrollSpeed / 20, accuracy: 0.001, "as fast on every screen")
        XCTAssertEqual(step(300, 200), 0)
    }

    // MARK: - Where the list comes open

    func testTheListComesOpenAtACardThatActsOutOfView() {
        let long: [PolkaTool: CGFloat] = [.falling: 54, .hide: 400, .takes: 300]
        func card(_ acting: Set<PolkaTool>, scroll: CGFloat = 0, room: CGFloat = 450) -> PolkaTool? {
            PolkaToolArrival.card(three, heights: long, acting: acting, lead: 12, scroll: scroll, room: room)
        }
        XCTAssertNil(card([]))
        XCTAssertNil(card([.hide]), "its head and the first of it are in view")
        XCTAssertEqual(card([.takes]), .takes)
        XCTAssertEqual(card([.hide], scroll: 200), .hide, "above what is seen")
        XCTAssertNil(card([.hide, .takes]), "one of them is in view")
    }

    // MARK: - Why a tool waits

    func testAToolIsPaleOnlyWhereItHasNothingToTake() {
        func why(_ tool: PolkaTool, _ place: PolkaToolWaits.Place, shownOnly: Bool = false, noChord: Bool = false) -> String? {
            PolkaToolWaits.why(tool, at: place, shownOnly: shownOnly, noChord: noChord)
        }
        for tool in PolkaTool.allCases {
            XCTAssertNil(why(tool, .withNotes), "\(tool)")
            XCTAssertEqual(why(tool, .nowhere), [.falling, .takes].contains(tool) ? nil : "polkaPiece.tools.needNotes", "\(tool)")
        }
        XCTAssertNil(why(.takes, .withoutNotes), "a rest can be played too")
        XCTAssertNil(why(.naming, .withoutNotes), "and named")
        XCTAssertEqual(why(.naming, .withNotes, shownOnly: true), "polkaPiece.tools.mainOnly")
        XCTAssertEqual(why(.takes, .nowhere, shownOnly: true), "polkaPiece.tools.mainOnly")
        XCTAssertEqual(why(.hide, .withoutNotes), "polkaPiece.tools.needNotes")
        XCTAssertEqual(why(.chords, .withNotes, noChord: true), "polkaPiece.chords.none")
        XCTAssertEqual(why(.hide, .withNotes, shownOnly: true), "polkaPiece.tools.mainOnly")
        XCTAssertNil(why(.chords, .withNotes, shownOnly: true))
        XCTAssertNil(why(.falling, .withNotes, shownOnly: true))
    }
}
