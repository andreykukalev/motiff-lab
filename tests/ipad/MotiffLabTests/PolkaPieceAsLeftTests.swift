import XCTest

@testable import MotiffLab

/// A piece opened as it was left (PolkaPieceAsLeft; Andrei's assignment of 29.12; canvas NT-01) and «Место не выбрано»
/// (PolkaNoPlaceOffer; answer 6; canvas PS-07) on the kit's piece with its three phrases: what comes back, in silence;
/// where to begin, «С начала», after which the way back leads to it; what «Повтор» does with no place.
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
        await kit.leave(passage: second.span, at: cursor, share: 0.7, hands: .right, loop: false)
        await resume(kit, cursor: cursor)
        XCTAssertEqual(chosen(session), second.span)
        XCTAssertFalse(session.player.cycle, "the repeat as it was left, off")
        XCTAssertEqual(session.player.tempo.share, 0.7)
        XCTAssertEqual(session.player.sound.hands, .right)
        XCTAssertEqual(session.offers.asLeft.asking, PolkaPieceAsLeft.Left(place: second.span, cursor: cursor), "the shelf asks where to begin")
        XCTAssertNil(session.notice)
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
        session.player.tempo.share = 97.0 / 144
        session.player.sound.hands = .left
        await until { abs(session.player.tick - cursor) < 1 }
        await leave(session)

        let again = try await kit.reopened()
        defer { again.close() }
        again.session.score.rendered = true
        await resume(again, cursor: cursor)
        XCTAssertEqual(chosen(again.session), second.span)
        XCTAssertEqual(again.session.player.tempo.share, 97.0 / 144, accuracy: 0.000_001, "the file keeps it to a millionth")
        XCTAssertEqual(again.session.player.sound.hands, .left)
        XCTAssertFalse(again.session.player.cycle)
        XCTAssertNotNil(again.session.offers.asLeft.asking)
    }

    /// «Продолжить» takes the question away, in silence; Play then sounds from the cursor left, not from the start of the place
    /// or the piece.
    func testPlayGoesOnFromTheCursorLeft() async throws {
        let kit = try await opened()
        let (session, second) = (kit.session, PhrasePlace(unit: kit.units[1]))
        let cursor = second.span.lowerBound + 720
        await kit.leave(passage: second.span, at: cursor)
        await resume(kit, cursor: cursor)
        session.offers.asLeft.goOn()
        XCTAssertNil(session.offers.asLeft.asking)
        XCTAssertEqual(chosen(session), second.span, "the place stays")
        XCTAssertNotEqual(session.player.state, .playing)
        session.play()
        await until { session.player.state == .playing && session.player.tick > cursor + 10 }
        XCTAssertEqual(session.player.state, .playing)
        XCTAssertTrue((cursor..<second.span.upperBound).contains(session.player.tick), "from where it was left (\(session.player.tick))")
        XCTAssertNil(session.offers.asLeft.left, "it plays: it no longer stands as it was left")
        session.stopSound()
    }

    /// Moved after the piece opened, the cursor ends what it opened with, and the way back after «С начала» brings the moved one.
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
        await kit.leave(passage: second.span, at: cursor, share: 0.7, hands: .right, loop: false)
        await kit.session.offers.asLeft.resume()
        XCTAssertEqual(chosen(kit.session), second.span)
        await leave(kit.session)
        let left = await kit.left()
        XCTAssertEqual(left?.passage, second.span)
        XCTAssertEqual(left?.at ?? -1, cursor, accuracy: 1)
        XCTAssertEqual(left?.hands, .right)
        XCTAssertEqual(left?.tempoShare, 0.7)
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

    /// The second phrase in the window «Падающие ноты», opened with «Повтор» off, and the `cursor` inside it.
    private func inTheWindow(cursor: Double, _ kit: OpenedKitSession) async {
        let (session, second) = (kit.session, PhrasePlace(unit: kit.units[1]))
        session.score.shown = true
        session.phrases.choose(second)
        await until { session.player.selection == second.span && session.player.cycle }
        session.toggleRepeat()
        session.pressFalling()
        await until { session.tools.window.open && session.player.cycle }
        XCTAssertTrue(session.player.cycle, "the window repeats the place")
        session.toggleRepeat()
        XCTAssertTrue(session.player.cycle, "a touch of «Повтор» there does not turn it off")
        XCTAssertEqual(session.notice?.text, session.text["polkaPiece.falling.repeats"], "and says why")
        session.player.apply(.place(cursor))
        await until { abs(session.player.tick - cursor) < 1 }
    }

    /// Left with the window «Падающие ноты» open, where the place always repeats, the piece keeps «Повтор» as the musician
    /// had it, off (E-large-9): opened again it is in its usual notes, with the cursor where it was.
    func testLeftInTheWindowThePieceKeepsTheMusiciansOwnRepeat() async throws {
        let kit = try await opened()
        let second = PhrasePlace(unit: kit.units[1])
        let cursor = second.span.lowerBound + 720
        await inTheWindow(cursor: cursor, kit)
        await leave(kit.session)
        let left = await kit.left()
        XCTAssertEqual(left?.loop, false)
        let again = try await kit.reopened()
        defer { again.close() }
        let session = again.session
        await resume(again, cursor: cursor)
        XCTAssertFalse(session.tools.window.open)
        XCTAssertFalse(session.player.cycle, "off, as the musician left it")
        XCTAssertEqual(session.offers.asLeft.left, PolkaPieceAsLeft.Left(place: second.span, cursor: cursor))
    }

    /// «С начала» in the window, which stays with the whole piece, and back: the place comes back with the cursor where it
    /// stood, repeating there, and the musician's own repeat under that.
    func testBroughtBackInTheWindowTheCursorStandsWhereItStood() async throws {
        let kit = try await opened()
        let (session, second) = (kit.session, PhrasePlace(unit: kit.units[1]))
        let cursor = second.span.lowerBound + 720
        await inTheWindow(cursor: cursor, kit)
        session.offers.asLeft.toStart()
        await until { session.player.selection == nil && session.tools.repeats.ownRepeat == nil && session.player.tick < 1 }
        XCTAssertTrue(session.tools.window.open)
        XCTAssertEqual(session.wayBack.leads?.repeats, false)
        session.wayBack.go()
        await until { session.player.selection == second.span && session.player.cycle && session.tools.repeats.ownRepeat != nil }
        await until { abs(session.player.tick - cursor) < 1 }
        // What the repeat may do to the cursor comes with the engine's next reports.
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(session.player.selection, second.span)
        XCTAssertEqual(session.player.tick, cursor, accuracy: 1, "not at the place's start")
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

    func testAPieceLeftWithACursorAloneAsksToo() async throws {
        let kit = try await opened()
        let cursor = kit.units[1].onset
        await kit.leave(passage: nil, at: cursor)
        await resume(kit, cursor: cursor)
        XCTAssertNil(chosen(kit.session))
        XCTAssertEqual(kit.session.offers.asLeft.asking, PolkaPieceAsLeft.Left(place: nil, cursor: cursor))
    }

    func testAPieceNeverPlayedOrLeftAtItsStartAsksNothing() async throws {
        let kit = try await opened()
        await resume(kit, cursor: 0)
        XCTAssertNil(kit.session.offers.asLeft.asking, "never opened before")
        await kit.leave(passage: nil, at: 0)
        await resume(kit, cursor: 0)
        XCTAssertNil(kit.session.offers.asLeft.asking, "opened, and nothing done")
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
        await kit.leave(passage: second.span, at: cursor, share: 0.7, hands: .right)
        await resume(kit, cursor: cursor)

        asLeft.toStart()
        await until { self.chosen(session) == nil && session.player.selection == nil && session.player.tick < 1 }
        XCTAssertNil(chosen(session))
        XCTAssertEqual(session.player.tick, 0, accuracy: 1)
        XCTAssertNotEqual(session.player.state, .playing)
        XCTAssertEqual(session.player.tempo.share, 0.7, "the speed and the hand stay")
        XCTAssertEqual(session.player.sound.hands, .right)
        XCTAssertNil(session.notice, "the way back is the shelf's")
        XCTAssertNil(asLeft.asking)
        XCTAssertEqual(session.wayBack.leads?.place?.ticks, second.span)

        session.wayBack.go()
        await until { self.chosen(session) == second.span && abs(session.player.tick - cursor) < 1 }
        XCTAssertEqual(chosen(session), second.span)
        XCTAssertEqual(session.player.tick, cursor, accuracy: 1)
        XCTAssertTrue(session.player.cycle)
        XCTAssertNil(session.wayBack.leads, "it left no place, so there is none to go to")
        XCTAssertNil(asLeft.asking, "it is not asked again")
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

    /// Behaviour 4.4.3: «Повтор» with no place chooses nothing and tells no notice; the dashed frame stands out for a moment, the
    /// question where to begin giving way to it, and the frame's touch takes the place.
    func testRepeatWithNoPlacePointsAtTheFrameWhereATouchTakesThePlace() async throws {
        let kit = try await opened()
        let (session, offer) = (kit.session, kit.session.offers.noPlace)
        let second = PhrasePlace(unit: kit.units[1])
        await kit.leave(passage: nil, at: second.span.lowerBound)
        await resume(kit, cursor: second.span.lowerBound)
        XCTAssertNotNil(session.offers.asLeft.asking)

        session.offers.pointAtPlace()
        XCTAssertNil(session.offers.asLeft.asking)
        await until { offer.pointed }
        XCTAssertTrue(offer.pointed)
        XCTAssertNil(chosen(session), "nothing is chosen by itself")
        XCTAssertNil(session.notice)
        await until { !offer.pointed }
        XCTAssertFalse(offer.pointed, "for a moment")

        session.offers.pointAtPlace()
        await until { offer.pointed }
        offer.choose(second.span)
        await until { self.chosen(session) == second.span && session.player.cycle }
        XCTAssertEqual(chosen(session), second.span)
        XCTAssertTrue(session.player.cycle, "the repeat on")
        XCTAssertNotEqual(session.player.state, .playing, "no sound")
        XCTAssertFalse(offer.pointed)
    }

    /// What VoiceOver hears of it: what the frame offers, or how a place is chosen where the page has no bars to offer.
    func testRepeatWithNoPlaceTellsVoiceOverWhatTheFrameTakes() async throws {
        let kit = try await opened()
        let (offer, bars) = (kit.session.offers.noPlace, kit.session.player.barBeats.bars)
        let russian = UIText.of("ru"), none = kit.session.text["polkaPiece.strip.noPlace"] + ". "
        XCTAssertEqual(offer.said(nil), none + kit.session.text["polkaPiece.strip.noPlace.how"])
        let line = bars[8].start..<bars[11].end
        let address = try XCTUnwrap(kit.session.player.barBeats.address(of: line))
        XCTAssertEqual(offer.said(.line(line)), none + kit.session.text.format("polkaPiece.chooseLine.spoken", address.words(kit.session.text)))
        XCTAssertEqual(russian.format("polkaPiece.chooseLine.spoken", "такты 9–17"), "Выбрать строку, где курсор: такты 9–17")
    }

    /// PS-07: the line offered has its edges dashed in the notes only while the shelf offers it.
    func testALinesEdgesAreDashedWhileTheShelfOffersIt() throws {
        let line = PolkaPlaceAtCursor.Found.place(.line(0..<1920))
        XCTAssertEqual(PolkaNoPlaceOffer.dashed(line, chosen: false, away: false, asks: false), 0..<1920)
        XCTAssertNil(PolkaNoPlaceOffer.dashed(line, chosen: true, away: false, asks: false))
        XCTAssertNil(PolkaNoPlaceOffer.dashed(line, chosen: false, away: true, asks: false), "no shelf to take it from")
        XCTAssertNil(PolkaNoPlaceOffer.dashed(line, chosen: false, away: false, asks: true), "the shelf asks where to begin")
        XCTAssertNil(PolkaNoPlaceOffer.dashed(.reading, chosen: false, away: false, asks: false))
    }
}
