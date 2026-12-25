import XCTest

@testable import MotiffLab

/// Walking a label on the piece's screen (kit «Полка», «Метки приёмов»; brief 4.11.11; canvas T-04; review of #1077):
/// the place a walk comes to is a new place with its way back in the open strip, and the walk does not change the
/// place the piece was left at (PolkaPieceLife `leavingNow`); a place the musician makes ends the walk, and is kept
/// again. And a labelled place's
/// element for VoiceOver opens its sign's menu as a tap on the sign does. The kit's piece, its phrases marked
/// (KitPiece.phraseEnds), on a session wired as the screen wires it.
@MainActor
final class PolkaLabelWalkTests: XCTestCase {
    private var kit: OpenedKitSession?

    override func tearDown() async throws {
        kit?.close()
        kit = nil
        try await super.tearDown()
    }

    /// The kit's piece open on a session, its three phrases read.
    private func opened() async throws -> (session: PolkaPieceSession, units: [PhraseUnit]) {
        let kit = try await OpenedKitSession.open()
        self.kit = kit
        return (kit.session, kit.units)
    }

    /// A walk along «сексты» that stands at the phrase `unit`, the place a tap on its number selects.
    private func walk(to unit: PhraseUnit) -> PolkaLabelWalk {
        let span = PhrasePlace(unit: unit).span
        let place = LabelPlaceRef(project: "kit", onset: Int(span.lowerBound), end: Int(span.upperBound), at: "2026-12-14T09:00:00Z")
        return PolkaLabelWalk(label: "сексты", order: .pieces, place: place)
    }

    /// Waits until `holds`, for what a touch starts and a task finishes; fails with `what` after five seconds.
    private func eventually(_ what: String, _ holds: @escaping () -> Bool) async throws {
        await until { holds() }
        XCTAssertTrue(holds(), what)
    }

    func testAWalkKeepsThePlaceThePieceWasLeftAt() async throws {
        let (session, units) = try await opened()
        let before = PhrasePlace(unit: units[0]).span
        await kit?.leave(passage: before, at: before.lowerBound)
        let kept = await kit?.left()?.passage
        XCTAssertEqual(kept, before)

        await session.labels.arrive(at: walk(to: units[1]))
        XCTAssertNotNil(session.labels.heldWalk, "the walk holds the place it came to")
        XCTAssertEqual(session.strip.opening, .held(.walk), "the strip opens with the walk's ways on")
        await leave(session)
        let after = await kit?.left()?.passage
        XCTAssertEqual(after, before, "the piece opens next time where the musician worked on it themself")
    }

    func testAPlaceOfTheMusiciansOwnEndsTheWalkAndIsKeptAgain() async throws {
        let (session, units) = try await opened()
        await session.labels.arrive(at: walk(to: units[1]))
        XCTAssertNotNil(session.labels.heldWalk)

        let own = PhrasePlace(unit: units[2])
        session.phrases.choose(own)
        try await eventually("the phrase chosen is the place") { session.phrases.place == own }
        XCTAssertNil(session.labels.heldWalk, "a place the musician makes is theirs")
        XCTAssertFalse(session.labels.walkBringsBack)
        await leave(session)
        let after = await kit?.left()?.passage
        XCTAssertEqual(after, own.span, "and the piece is left at it")
    }

    func testTheStripBringsBackThePlaceBeforeTheWalk() async throws {
        let (session, units) = try await opened()
        let before = PhrasePlace(unit: units[0])
        session.phrases.choose(before)
        try await eventually("the musician's own place") { session.phrases.place == before }
        XCTAssertFalse(session.labels.walkBringsBack, "no walk yet")

        await session.labels.arrive(at: walk(to: units[1]))
        XCTAssertTrue(session.labels.walkBringsBack, "«Вернуть прежнее» stands in the strip while the walk holds the place")
        session.closeNotice()
        session.labels.bringBackFromWalk()
        try await eventually("the place before the walk is back, the notice gone or not") { session.phrases.place == before }
        XCTAssertNil(session.labels.heldWalk)
        XCTAssertFalse(session.labels.walkBringsBack)
    }

    func testALabelledPlacesElementOpensItsSignsMenuAndChoosesThePlace() async throws {
        let (session, units) = try await opened()
        let place = PhrasePlace(unit: units[1]).span
        let frame = CGRect(x: 288, y: 256, width: 44, height: 44)
        session.labels.signTapped(place, at: frame)
        XCTAssertEqual(session.labels.menu, PolkaPieceLabelsModel.Menu(place: place, sign: frame), "the menu at the element")
        try await eventually("the place is chosen") { session.labels.placeTicks == place }
        XCTAssertNotNil(session.labels.menu, "and the menu stays for its place")
        session.labels.signTapped(place, at: frame)
        XCTAssertNil(session.labels.menu, "touched again, the menu closes")
    }

    /// Issue #1331: a label taken off by its chip is told with «Вернуть», as from the sign's menu; put again by the chip, the
    /// notice, whose way back is of no use then, goes.
    func testALabelTakenOffByItsChipComesBack() async throws {
        let (session, units) = try await opened()
        let labels = session.labels
        session.phrases.choose(PhrasePlace(unit: units[1]))
        try await eventually("the place is chosen") { labels.placeTicks != nil }
        func named(_ names: [String]) -> Bool { labels.places.names(at: labels.placeTicks) == names }
        labels.toggle("сексты")
        try await eventually("the label is put") { named(["сексты"]) }
        labels.toggle("сексты")
        try await eventually("taken off, with the way back") { named([]) && session.told.notice?.offer == .putLabelBack }
        labels.putBack()
        try await eventually("the label is back") { named(["сексты"]) }
        XCTAssertNil(session.told.notice)

        labels.toggle("сексты")
        try await eventually("taken off again") { session.told.notice?.offer == .putLabelBack }
        labels.toggle("сексты")
        try await eventually("put by its chip") { named(["сексты"]) && session.told.notice == nil }

        // Off and on at once: put on before the first step is told, it has no way back to offer.
        await session.labels.arrive(at: walk(to: units[1]))
        session.closeNotice()
        labels.toggle("сексты")
        try await eventually("off on the chip") { named([]) }
        labels.toggle("сексты")
        try await eventually("on again") { named(["сексты"]) }
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertNotEqual(session.told.notice?.offer, .putLabelBack)
    }

    /// Where the screen names the chosen place (reviews of #1081 and #1084): a panel's row and the title of «Метка
    /// приёма» write its bars in numerals; VoiceOver hears the row's bars in words.
    func testThePlacesRowAndTheLabelsTitleWriteNumeralsAndTheRowIsSaidInWords() async throws {
        let (session, units) = try await opened()
        let own = PhrasePlace(unit: units[1])
        session.phrases.choose(own)
        try await eventually("the phrase chosen is the place") { session.phrases.place == own }
        let chosen = try XCTUnwrap(session.score.selectionModel.selection)
        let address = session.address(of: chosen)
        let bars = address.text
        let said = address.words(session.text)
        XCTAssertEqual(bars, "4.3–8.2", "numerals alone, with the beats the phrase starts and ends on (F-01)")

        let row = session.panelPlace(chosen)
        XCTAssertTrue(row.handwritten, "the musician's own phrase")
        XCTAssertEqual(row.bars, bars)
        XCTAssertEqual(row.said, "\(row.name), \(said)")
        XCTAssertEqual(PolkaPieceLabelPicker.title(session), session.text.format("polkaPiece.label.title.place", bars))
        let signs = PolkaSignWords.title(address, session.text)
        XCTAssertEqual(signs.shown, session.text.format("polkaPiece.signs.in", bars))
        XCTAssertEqual(signs.spoken, session.text.format("polkaPiece.signs.in.spoken", said))
    }
}
