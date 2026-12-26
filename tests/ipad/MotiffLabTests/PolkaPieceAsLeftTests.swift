import XCTest

@testable import MotiffLab

/// A piece opened as it was left (PolkaPieceAsLeft; Andrei's answer 5 of 23.12; canvas F-08, F-13) and «Место не выбрано»
/// (PolkaNoPlaceOffer; answer 6; canvas PS-07) on the kit's piece with its three phrases: what comes back, in silence;
/// «С начала пьесы», after which the way back leads to it; what the strip offers with no place.
@MainActor
final class PolkaPieceAsLeftTests: XCTestCase {
    private var kit: OpenedKitSession?

    override func tearDown() async throws {
        kit?.close()
        kit = nil
        try await super.tearDown()
    }

    /// The kit's piece on a session whose pages count as drawn.
    private func opened(sound: Bool = true, resumed: Bool = true) async throws -> OpenedKitSession {
        let kit = try await OpenedKitSession.open(sound: sound, resumed: resumed)
        self.kit = kit
        kit.session.score.rendered = true
        return kit
    }

    /// The piece opened as `appeared` opens it, once the player tells the cursor `at`.
    private func resume(_ kit: OpenedKitSession, cursor at: Double) async {
        let session = kit.session
        await session.offers.asLeft.resume()
        session.offers.asLeft.opened()
        await until { abs(session.player.tick - at) < 1 }
        XCTAssertEqual(session.player.tick, at, accuracy: 1, "the cursor stands where it was left")
        XCTAssertNotEqual(session.player.state, .playing, "in silence")
    }

    private func chosen(_ session: PolkaPieceSession) -> Range<Double>? {
        session.score.selectionModel.selection.map { $0.onset..<$0.end }
    }

    func testAPieceLeftWithAPlaceComesBackWhole() async throws {
        let kit = try await opened()
        let (session, second) = (kit.session, PhrasePlace(unit: kit.units[1]))
        let cursor = second.span.lowerBound + 720
        await kit.leave(passage: second.span, at: cursor, tempoPercent: 70, hands: .right, loop: false)
        await resume(kit, cursor: cursor)
        XCTAssertEqual(chosen(session), second.span)
        XCTAssertFalse(session.player.cycle, "the repeat as it was left, off")
        XCTAssertEqual(session.player.tempoPercent, 70)
        XCTAssertEqual(session.player.sound.hands, .right)
        XCTAssertEqual(session.strip.opening, .held(.opening))
        XCTAssertEqual(session.offers.asLeft.left, PolkaPieceAsLeft.Left(place: second.span, cursor: cursor))
        XCTAssertNil(session.notice, "the strip says it, no notice")
    }

    /// «Вернуться» (Andrei's scenario of 1.25): the piece left for another and opened again from its file has the place, the
    /// tempo, the hand and the repeat as they were, and the cursor.
    func testAPieceLeftForAnotherComesBackFromItsFileAsItWas() async throws {
        let kit = try await opened()
        let (session, second) = (kit.session, PhrasePlace(unit: kit.units[1]))
        let cursor = second.span.lowerBound + 720
        session.phrases.choose(second)
        await until { session.phrases.place == second && session.player.selection == second.span && session.player.cycle }
        session.player.apply(.cycle)
        session.player.apply(.place(cursor))
        session.player.tempoPercent = 85
        session.player.sound.hands = .left
        await until { abs(session.player.tick - cursor) < 1 }
        await leave(session)

        let again = try await kit.reopened()
        defer { again.close() }
        again.session.score.rendered = true
        await resume(again, cursor: cursor)
        XCTAssertEqual(chosen(again.session), second.span)
        XCTAssertEqual(again.session.player.tempoPercent, 85)
        XCTAssertEqual(again.session.player.sound.hands, .left)
        XCTAssertFalse(again.session.player.cycle)
        XCTAssertEqual(again.session.strip.opening, .held(.opening))
    }

    /// «Продолжить»: Play after the piece opened sounds from the cursor left, not from the start of the place or the piece.
    func testPlayGoesOnFromTheCursorLeft() async throws {
        let kit = try await opened()
        let (session, second) = (kit.session, PhrasePlace(unit: kit.units[1]))
        let cursor = second.span.lowerBound + 720
        await kit.leave(passage: second.span, at: cursor)
        await resume(kit, cursor: cursor)
        session.play()
        await until { session.player.state == .playing && session.player.tick > cursor + 10 }
        XCTAssertEqual(session.player.state, .playing)
        XCTAssertTrue((cursor..<second.span.upperBound).contains(session.player.tick), "from where it was left (\(session.player.tick))")
        XCTAssertNil(session.offers.asLeft.left, "it plays: it no longer stands as it was left")
        XCTAssertNil(session.strip.opening)
        session.stopSound()
    }

    /// Moved after the piece opened, the cursor ends «Как вы оставили», and the way back after «С начала пьесы» brings the moved one.
    func testACursorMovedSinceEndsAsLeftAndIsTheOneBroughtBack() async throws {
        try await move(from: 1440, to: 480)
    }

    /// The same where it was left at the very start, which the player, there already, tells as no change.
    func testACursorMovedFromThePiecesStartDoesToo() async throws {
        try await move(from: 0, to: 960)
    }

    private func move(from cursor: Double, to moved: Double) async throws {
        let kit = try await opened()
        let (session, first) = (kit.session, PhrasePlace(unit: kit.units[0]))
        let asLeft = session.offers.asLeft
        await kit.leave(passage: first.span, at: cursor)
        await resume(kit, cursor: cursor)
        XCTAssertNotNil(asLeft.left)
        // No musician is as fast as the player's next reports.
        try await Task.sleep(for: .milliseconds(200))
        session.player.apply(.place(moved))
        await until { abs(session.player.tick - moved) < 1 && asLeft.left == nil }
        XCTAssertNil(asLeft.left, "it no longer stands as it was left")

        asLeft.toStart()
        XCTAssertEqual(session.wayBack.leads?.cursor ?? -1, moved, accuracy: 1)
        await until { self.chosen(session) == nil && session.player.selection == nil && session.player.tick < 1 }
        session.wayBack.go()
        await until { self.chosen(session) == first.span && abs(session.player.tick - moved) < 1 }
        XCTAssertEqual(session.player.tick, moved, accuracy: 1)
    }

    /// With no sound the player tells no cursor and no hands: leaving keeps those the piece was left with (E-phrase-open-6).
    func testWithNoSoundThePieceKeepsWhereItWasLeft() async throws {
        let kit = try await opened(sound: false)
        let second = PhrasePlace(unit: kit.units[1])
        let cursor = second.span.lowerBound + 720
        await kit.leave(passage: second.span, at: cursor, tempoPercent: 70, hands: .right, loop: false)
        await kit.session.offers.asLeft.resume()
        XCTAssertEqual(chosen(kit.session), second.span)
        await leave(kit.session)
        let left = await kit.left()
        XCTAssertEqual(left?.passage, second.span)
        XCTAssertEqual(left?.at ?? -1, cursor, accuracy: 1)
        XCTAssertEqual(left?.hands, .right)
        XCTAssertEqual(left?.tempoPercent, 70)
        XCTAssertEqual(left?.loop, false)
    }

    /// With no sound a place chosen since has the cursor at its start, as a new place puts it (E-phrase-open-6).
    func testWithNoSoundAnotherPlaceIsKeptWithTheCursorAtItsStart() async throws {
        let kit = try await opened(sound: false)
        let (session, second) = (kit.session, PhrasePlace(unit: kit.units[1]))
        await kit.leave(passage: PhrasePlace(unit: kit.units[0]).span, at: 960)
        await session.offers.asLeft.resume()
        session.phrases.choose(second)
        await until { session.phrases.place == second && session.player.selection == second.span }
        await leave(session)
        let left = await kit.left()
        XCTAssertEqual(left?.passage, second.span)
        XCTAssertEqual(left?.at ?? -1, second.span.lowerBound, accuracy: 1)
    }

    /// The second phrase left in «Ноты крупно» with «Повтор» off and the cursor inside it, and the piece opened again.
    private func reopenedInLarge(cursor: Double, _ kit: OpenedKitSession) async throws -> OpenedKitSession {
        let (session, second) = (kit.session, PhrasePlace(unit: kit.units[1]))
        session.score.shown = true
        session.phrases.choose(second)
        await until { session.player.selection == second.span && session.player.cycle }
        session.toggleRepeat()
        session.tools.window.show(.notes)
        await until { session.tools.window.open && session.player.cycle }
        XCTAssertTrue(session.player.cycle, "«Ноты крупно» repeats the place")
        session.toggleRepeat()
        XCTAssertTrue(session.player.cycle, "a touch of «Повтор» there does not turn it off")
        XCTAssertEqual(session.notice?.text, session.text["polkaPiece.falling.repeats"], "and says why")
        session.player.apply(.place(cursor))
        await until { abs(session.player.tick - cursor) < 1 }
        await leave(session)
        let left = await kit.left()
        XCTAssertEqual(left?.focused, true)
        XCTAssertEqual(left?.loop, false)

        let again = try await kit.reopened()
        again.session.score.rendered = true
        again.session.score.shown = true
        await resume(again, cursor: cursor)
        // What «Ноты крупно» does to the repeat as it opens comes on a later turn.
        try await Task.sleep(for: .milliseconds(200))
        return again
    }

    /// Left with «Ноты крупно» open, where the place always repeats, the piece keeps «Повтор» as the musician had it, off
    /// (E-large-9): opened again it is in «Ноты крупно» with the cursor where it was, and the repeat off once that closes.
    func testLeftInLargeThePieceKeepsTheMusiciansOwnRepeat() async throws {
        let kit = try await opened()
        let second = PhrasePlace(unit: kit.units[1])
        let cursor = second.span.lowerBound + 720
        let again = try await reopenedInLarge(cursor: cursor, kit)
        defer { again.close() }
        let session = again.session
        XCTAssertTrue(session.tools.window.open)
        XCTAssertTrue(session.player.cycle, "«Ноты крупно» repeats it again")
        XCTAssertEqual(session.player.tick, cursor, accuracy: 1, "which moves no cursor")
        XCTAssertEqual(session.offers.asLeft.left, PolkaPieceAsLeft.Left(place: second.span, cursor: cursor))
        session.tools.window.close()
        await until { !session.player.cycle }
        XCTAssertFalse(session.player.cycle, "off, as the musician left it")
    }

    /// «С начала пьесы» in «Ноты крупно», which stays with the start's notes, and back: the place comes back with the
    /// musician's own repeat kept under the one held there.
    func testBroughtBackAfterLargeTheRepeatIsTheMusicians() async throws {
        let kit = try await opened()
        let second = PhrasePlace(unit: kit.units[1])
        let again = try await reopenedInLarge(cursor: second.span.lowerBound + 720, kit)
        defer { again.close() }
        let session = again.session
        session.offers.asLeft.toStart()
        await until { session.player.selection == nil && !session.player.cycle }
        XCTAssertTrue(session.tools.window.open)
        XCTAssertEqual(session.wayBack.leads?.repeats, false)
        session.wayBack.go()
        await until { session.player.selection == second.span && session.player.cycle }
        XCTAssertEqual(session.player.selection, second.span)
        XCTAssertEqual(session.tools.repeats.ownRepeat, false)
        session.tools.window.close()
        await until { !session.player.cycle }
        XCTAssertFalse(session.player.cycle)
    }

    /// Left again before it is back where it was left, the piece keeps that point (E-phrase-open-6).
    func testAPieceLeftWhileItOpensKeepsWhereItWasLeft() async throws {
        let kit = try await opened(resumed: false)
        let second = PhrasePlace(unit: kit.units[1])
        let cursor = second.span.lowerBound + 720
        await kit.leave(passage: second.span, at: cursor)
        XCTAssertNil(kit.session.offers.asLeft.leaving, "it still opens")
        await leave(kit.session)
        let left = await kit.left()
        XCTAssertEqual(left?.passage, second.span)
        XCTAssertEqual(left?.at ?? -1, cursor, accuracy: 1)
    }

    /// The cursor outside the place stays there: the place waits for it.
    func testACursorOutsideThePlaceStaysThere() async throws {
        let kit = try await opened()
        let first = PhrasePlace(unit: kit.units[0])
        let cursor = kit.units[2].onset
        await kit.leave(passage: first.span, at: cursor)
        await resume(kit, cursor: cursor)
        XCTAssertEqual(chosen(kit.session), first.span)
        XCTAssertTrue(kit.session.player.cycle)
    }

    func testAPieceLeftWithACursorAloneOpensTheStripWithNoPlace() async throws {
        let kit = try await opened()
        let cursor = kit.units[1].onset
        await kit.leave(passage: nil, at: cursor)
        await resume(kit, cursor: cursor)
        XCTAssertNil(chosen(kit.session))
        XCTAssertEqual(kit.session.strip.opening, .held(.opening))
        XCTAssertTrue(kit.session.offers.asLeft.awayFromStart)
    }

    func testAPieceNeverPlayedOrLeftAtItsStartOpensThin() async throws {
        let kit = try await opened()
        await resume(kit, cursor: 0)
        XCTAssertNil(kit.session.strip.opening, "never opened before")
        await kit.leave(passage: nil, at: 0)
        await resume(kit, cursor: 0)
        XCTAssertNil(kit.session.strip.opening, "opened, and nothing done")
    }

    /// The remembered place past the end of the notes, as after another file of the piece: the piece opens and says so.
    func testAPlaceTheNotesNoLongerHoldIsSaidToBeGone() async throws {
        let kit = try await opened()
        let session = kit.session
        let end = try XCTUnwrap(session.player.barBeats.bars.last?.end)
        let last = try XCTUnwrap(session.player.barBeats.marks.last?.at)
        await kit.leave(passage: (end + 1920)..<(end + 3840), at: end + 1920)
        await resume(kit, cursor: last)
        XCTAssertNil(chosen(session))
        XCTAssertEqual(session.notice?.text, session.text["polkaPiece.asLeft.placeGone"])
    }

    func testFromTheStartClearsThePlaceInSilenceAndTheWayBackBringsAllBack() async throws {
        let kit = try await opened()
        let (session, second) = (kit.session, PhrasePlace(unit: kit.units[1]))
        let asLeft = session.offers.asLeft
        let cursor = second.span.lowerBound + 720
        await kit.leave(passage: second.span, at: cursor, tempoPercent: 70, hands: .right)
        await resume(kit, cursor: cursor)

        asLeft.toStart()
        await until { self.chosen(session) == nil && session.player.selection == nil && session.player.tick < 1 }
        XCTAssertNil(chosen(session))
        XCTAssertEqual(session.player.tick, 0, accuracy: 1)
        XCTAssertNotEqual(session.player.state, .playing)
        XCTAssertEqual(session.player.tempoPercent, 70, "the speed and the hand stay")
        XCTAssertEqual(session.player.sound.hands, .right)
        XCTAssertNil(session.notice, "the way back is the shelf's")
        XCTAssertEqual(session.strip.opening, .held(.opening), "which stays")
        XCTAssertFalse(asLeft.awayFromStart)
        XCTAssertEqual(session.wayBack.leads?.place?.ticks, second.span)

        session.wayBack.go()
        await until { self.chosen(session) == second.span && abs(session.player.tick - cursor) < 1 }
        XCTAssertEqual(chosen(session), second.span)
        XCTAssertEqual(session.player.tick, cursor, accuracy: 1)
        XCTAssertTrue(session.player.cycle)
        XCTAssertNil(session.wayBack.leads, "it left no place, so there is none to go to")
        XCTAssertNil(session.strip.opening, "a place chosen closes the strip")
        XCTAssertNil(session.notice, "no new place to tell")
    }

    /// Left with the cursor alone, the piece has the way back to that cursor from its start; a place chosen ends it.
    func testFromTheStartWithNoPlaceTheWayBackLeadsToTheCursor() async throws {
        let kit = try await opened()
        let (session, cursor) = (kit.session, kit.units[1].onset)
        await kit.leave(passage: nil, at: cursor)
        await resume(kit, cursor: cursor)
        session.offers.asLeft.toStart()
        await until { session.player.tick < 1 }
        XCTAssertNil(session.wayBack.leads?.place)
        session.wayBack.go()
        await until { abs(session.player.tick - cursor) < 1 }
        XCTAssertEqual(session.player.tick, cursor, accuracy: 1)
        XCTAssertNil(session.wayBack.leads)

        session.offers.asLeft.toStart()
        let third = PhrasePlace(unit: kit.units[2])
        session.phrases.choose(third)
        await until { session.phrases.place == third && session.wayBack.leads == nil }
        XCTAssertNil(session.wayBack.leads)
        XCTAssertNil(session.offers.asLeft.left)
        XCTAssertNil(session.strip.opening)
    }

    func testTheCursorIsKeptWithinThePiece() {
        let beats = BarBeats(marks: (1...2).flatMap { bar in
            (1...4).map { BarBeats.Mark(at: Double((bar - 1) * 1920 + ($0 - 1) * 480), place: BarBeat(bar: bar, beat: $0)) }
        })
        XCTAssertEqual(PolkaPieceAsLeft.inPiece(960, beats: beats), 960)
        XCTAssertEqual(PolkaPieceAsLeft.inPiece(-5, beats: beats), 0)
        XCTAssertEqual(PolkaPieceAsLeft.inPiece(3840, beats: beats), 3360, "the last beat")
        XCTAssertEqual(PolkaPieceAsLeft.inPiece(9600, beats: BarBeats()), 9600, "before the beats are read, as it is")
    }

    // MARK: - No place

    func testRepeatWithNoPlaceOffersTheOwnPhraseAtTheCursorAndChoosesIt() async throws {
        let kit = try await opened()
        let session = kit.session
        let first = PhrasePlace(unit: kit.units[0])
        session.offers.noPlace.ask()
        XCTAssertEqual(session.strip.opening, .held(.noPlace))
        await until { session.offers.noPlace.offer == .place(.phrase(first)) }
        XCTAssertEqual(session.offers.noPlace.offer, .place(.phrase(first)))
        XCTAssertEqual(session.offers.noPlace.title(.phrase(first)), session.text.format("polkaPiece.choosePhrase", "1"))

        session.offers.noPlace.choose(first.span)
        await until { self.chosen(session) == first.span && session.player.cycle }
        XCTAssertEqual(chosen(session), first.span)
        XCTAssertTrue(session.player.cycle, "the repeat on")
        XCTAssertNotEqual(session.player.state, .playing, "no sound")
        XCTAssertNil(session.strip.opening)
        XCTAssertNil(session.offers.noPlace.offer)
    }

    /// The cursor after the last own phrase and a page that tells no bars, as a PDF with no notes: no button.
    func testWithNoPhraseAndNoBarsThereIsNothingToChoose() async throws {
        let kit = try await opened()
        let session = kit.session
        let after = try XCTUnwrap(kit.units.last).end + 1920
        session.player.apply(.place(after))
        await until { abs(session.player.tick - after) < 1 }
        session.offers.noPlace.ask()
        await until { session.offers.noPlace.offer == .nothing }
        XCTAssertEqual(session.offers.noPlace.offer, .nothing)
        session.strip.take(.outside)
        XCTAssertNil(session.offers.noPlace.offer, "the offer goes with the strip")
    }

    /// With a panel open the strip stays thin, so a notice has the same button.
    func testWithAPanelOpenANoticeHasTheButton() async throws {
        let kit = try await opened()
        let session = kit.session
        let first = PhrasePlace(unit: kit.units[0])
        session.strip.panel(open: true)
        session.offers.noPlace.ask()
        await until { session.notice != nil }
        XCTAssertEqual(session.notice?.text, session.text["polkaPiece.strip.noPlace"])
        XCTAssertEqual(session.notice?.offer, .choosePlace(first.span, title: session.text.format("polkaPiece.choosePhrase", "1")))
        XCTAssertNil(session.strip.opening)
    }
}
