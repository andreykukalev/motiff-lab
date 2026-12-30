import XCTest

@testable import MotiffLab

/// The one cursor on the notes of «Полка» (17.12, kit «Курсор звука, место и что звучит», canvas C-03; brief 6.8.4 item
/// 6; PolkaPieceSession): the session hands the playback model how the musician changed the place, from the selection's
/// own history (SelectionModel.changed); a new place is told with «Вернуть прежнее», which brings back the place and the
/// cursor where it stood; a notice whose way back would take back another step goes. The engine is not running here, so
/// the cursor before every change stands at 0, but for «Такт до места», which needs the piece's beats: there the kit's
/// piece is loaded and sounds nothing.
@MainActor
final class PolkaPieceCursorTests: XCTestCase {
    private let first = ScoreSelection(onset: 1_920, end: 2_400, firstBar: 5, lastBar: 5)
    private let second = ScoreSelection(onset: 4_800, end: 5_280, firstBar: 11, lastBar: 11)

    private func session(_ id: Int32) -> PolkaPieceSession {
        let session = PolkaPieceSession(piece: OpenPiece(id: id, title: "None", pages: [], timemap: ""))
        session.score.selectionModel.open(session.piece)
        session.wire()
        return session
    }

    /// The kit's piece with its sound loaded, so the player has its beats, the session wired as the screen wires it; the
    /// test shuts the player down and closes the piece.
    private func loaded() async throws -> PolkaPieceSession {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        let session = PolkaPieceSession(piece: piece)
        await session.player.load(piece: piece.id)
        session.score.selectionModel.open(piece)
        session.wire()
        return session
    }

    /// Bars `bars` of the loaded piece as a place, from the player's beats.
    private func place(_ bars: ClosedRange<Int>, in session: PolkaPieceSession) throws -> ScoreSelection {
        let span = try XCTUnwrap(session.player.barBeats.span(bars: bars), "the piece has bars \(bars)")
        return ScoreSelection(onset: span.lowerBound, end: span.upperBound, firstBar: bars.lowerBound, lastBar: bars.upperBound)
    }

    /// The place changed by the musician as ScoreController.select does it: a step of the history, the selection, then
    /// what Play takes for it, which the session follows.
    private func choose(_ place: ScoreSelection?, in session: PolkaPieceSession, replaces: Bool = false) {
        let selection = session.score.selectionModel
        selection.record(from: selection.selection, to: place, gesture: nil, replaces: replaces)
        selection.answered(place)
        session.score.focusModel.updatePlayRange()
    }

    func testAStepOfThePlacesHistoryMovesTheCursorByItsKind() {
        XCTAssertEqual(PolkaPieceSession.placeChange(.create), .new, "a place made where there was none")
        XCTAssertEqual(PolkaPieceSession.placeChange(.replace), .new, "a place chosen in place of another")
        XCTAssertEqual(PolkaPieceSession.placeChange(.change), .edge, "an edge moved")
        XCTAssertEqual(PolkaPieceSession.placeChange(.clear), .kept)
        XCTAssertEqual(PolkaPieceSession.placeChange(nil), .kept, "the resume point, Undo, Redo")
    }

    func testTheSelectionSaysHowItChangedLast() {
        let session = session(9_000_801)
        let selection = session.score.selectionModel
        selection.record(from: nil, to: first, gesture: nil)
        XCTAssertEqual(selection.changed, .create)
        selection.record(from: first, to: second, gesture: nil, replaces: true)
        XCTAssertEqual(selection.changed, .replace)
        selection.record(from: second, to: ScoreSelection(onset: 4_800, end: 5_760, firstBar: 11, lastBar: 12), gesture: nil)
        XCTAssertEqual(selection.changed, .change)
        selection.record(from: second, to: second, gesture: "edge-1")
        XCTAssertEqual(selection.changed, .change, "a gesture that ends where its step began moved an edge at most")
    }

    func testANewPlaceTakesTheCursorToItsStartAndIsToldWithTheWayBack() {
        let session = session(9_000_802)
        choose(first, in: session)
        XCTAssertEqual(session.player.selection, 1_920..<2_400)
        XCTAssertFalse(session.player.leadIn, "the cursor is at the place's start, inside it")
        XCTAssertEqual(session.notice?.text, session.text.format("polkaPiece.newPlace", "5."), "two to four words, the bar in numerals")
        XCTAssertEqual(session.notice?.spoken, [session.text.format("polkaPiece.newPlace", barsText(5, 5, session.text)),
                                                session.text["polkaPiece.newPlace.more.stopped"]].joined(separator: ". "),
                       "VoiceOver has the bar in words")
        XCTAssertEqual(session.notice?.detail, session.text["polkaPiece.newPlace.more.stopped"], "the rest behind the (i)")
        XCTAssertEqual(session.notice?.bringsBack, true)
        XCTAssertEqual(session.notice?.cursor, 0, "the cursor where it stood, for «Вернуть прежнее»")
    }

    func testAPlaceChosenInPlaceOfAnotherIsANewPlace() {
        let session = session(9_000_803)
        choose(first, in: session)
        session.closeNotice()
        choose(second, in: session, replaces: true)
        XCTAssertEqual(session.player.selection, 4_800..<5_280)
        XCTAssertEqual(session.notice?.text, session.text.format("polkaPiece.newPlace", "11."))
        XCTAssertEqual(session.notice?.bringsBack, true)
    }

    func testAnEdgeMovedIsNoNewPlace() {
        let session = session(9_000_804)
        choose(first, in: session)
        session.closeNotice()
        choose(ScoreSelection(onset: 1_920, end: 2_880, firstBar: 5, lastBar: 6), in: session)
        XCTAssertEqual(session.player.selection, 1_920..<2_880)
        XCTAssertEqual(session.notice?.text, session.text.format("polkaPiece.edgeMoved", "5–6"), "BP-08: what the place is now")
        XCTAssertEqual(session.notice?.bringsBack, true)
        XCTAssertNil(session.notice?.cursor, "the place grew; the cursor stays where it is inside it")
    }

    func testBringingBackPutsThePlaceAndTheCursorBack() {
        let session = session(9_000_805)
        choose(first, in: session)
        choose(second, in: session, replaces: true)
        XCTAssertEqual(session.notice?.cursor, 0)
        session.bringBack()
        XCTAssertNil(session.notice)
        // The place before, as Undo selects it again through music-core (no step of the player's).
        session.score.selectionModel.answered(first)
        session.score.focusModel.updatePlayRange()
        XCTAssertEqual(session.player.selection, 1_920..<2_400)
        XCTAssertTrue(session.player.cycle)
        XCTAssertTrue(session.player.leadIn, "the cursor back at 0, before the place with «Повтор» on: a lead-in into it")
        XCTAssertNil(session.notice, "a place brought back is told no more")
    }

    /// A double tap's first tap moves the cursor (the page's); the new place its second tap chooses brings the cursor
    /// back to where it stood before that tap, not to the beat tapped (screenshots run 50331946690: the place came back
    /// and the cursor played on after it).
    func testTheWayBackOfADoubleTapsPlaceIsTheCursorBeforeItsFirstTap() {
        let now = ContinuousClock.now
        let tap = PolkaCursorReturn.TapMove(from: 2_640, beat: 8_160..<8_400, at: now)
        let place = 7_920.0..<8_640.0
        XCTAssertEqual(PolkaCursorReturn.cursorBefore(place, standing: 8_355, tap: tap, now: now + .milliseconds(400)), 2_640,
                       "the tap began the double tap that made the place")
        XCTAssertEqual(PolkaCursorReturn.cursorBefore(place, standing: 8_355, tap: tap, now: now + .seconds(3)), 8_355,
                       "a tap long before is a tap of its own")
        XCTAssertEqual(PolkaCursorReturn.cursorBefore(4_800..<5_280, standing: 8_355, tap: tap, now: now), 8_355,
                       "a place that does not hold the beat tapped was not made by that tap")
        XCTAssertEqual(PolkaCursorReturn.cursorBefore(place, standing: 8_355, tap: nil, now: now), 8_355, "no tap")
    }

    func testAPlaceClearedIsToldWithTheWayBack() {
        let session = session(9_000_806)
        choose(first, in: session)
        session.closeNotice()
        choose(nil, in: session)
        XCTAssertNil(session.player.selection)
        XCTAssertEqual(session.notice?.text, session.text.format("polkaPiece.cleared", "5."))
        XCTAssertEqual(session.notice?.spoken, session.text.format("polkaPiece.cleared", barsText(5, 5, session.text)))
        XCTAssertEqual(session.notice?.bringsBack, true)
        XCTAssertNil(session.notice?.cursor, "a clear leaves the cursor where it is")
    }

    /// E-addbar-4: «Убрать N.» takes back the bar it added and nothing else. The place it made told late, as the
    /// play range follows, keeps it; an edge moved after it takes the notice away, which would otherwise undo the edge.
    func testTheAddedBarsWayBackGoesOnceThePlaceIsAnother() {
        let session = session(9_000_807)
        choose(first, in: session)
        session.closeNotice()
        let added = ScoreSelection(onset: 1_920, end: 2_880, firstBar: 5, lastBar: 6)
        let selection = session.score.selectionModel
        selection.record(from: first, to: added, gesture: nil)
        selection.answered(added)
        session.tellAdded(6, to: first)
        XCTAssertEqual(session.notice?.backTitle, session.text.format("polkaPiece.removeBar", "6."))
        session.score.focusModel.updatePlayRange()
        XCTAssertNotNil(session.notice, "the place the bar made, as Play takes it after the notice: the notice stays")
        choose(ScoreSelection(onset: 1_440, end: 2_880, firstBar: 4, lastBar: 6), in: session)
        XCTAssertNotEqual(session.notice?.backTitle, session.text.format("polkaPiece.removeBar", "6."), "an edge moved after it: it is no longer offered")
        XCTAssertEqual(session.notice?.made, 1_440..<2_880, "the edge's own way back is")
    }

    /// The same for a new place's «Вернуть прежнее»: an edge moved after it has its own way back instead.
    func testANewPlacesWayBackGoesOnceAnEdgeMoves() {
        let session = session(9_000_808)
        choose(first, in: session)
        XCTAssertNotNil(session.notice)
        choose(ScoreSelection(onset: 1_920, end: 2_880, firstBar: 5, lastBar: 6), in: session)
        XCTAssertEqual(session.notice?.made, 1_920..<2_880, "the way back undoes the edge, and says so")
        XCTAssertEqual(session.notice?.text, session.text.format("polkaPiece.edgeMoved", "5–6"))
    }

    /// «Такт до места» (brief 4.4.3, E-leadbar-2, E-leadbar-4) as the player takes it: on, the player sounds from the start
    /// of the bar before the place to the place's end, the place unchanged; a new place keeps the bar before it, and its
    /// notice says what sounds from there, the cursor at its start; off, the place alone sounds again.
    func testTheLeadBarIsWhatThePlayerSounds() async throws {
        let session = try await loaded()
        defer {
            session.player.shutdown()
            _ = MusicCore.close(piece: session.piece.id)
        }
        XCTAssertTrue(session.player.ready, "the notes' sound loaded")
        let fifth = try place(5...6, in: session)
        choose(fifth, in: session)
        XCTAssertEqual(session.player.selection, fifth.onset..<fifth.end, "off: the place alone")
        session.closeNotice()

        session.toggleLeadBar()
        let fourth = try place(4...4, in: session)
        XCTAssertEqual(session.player.selection, fourth.onset..<fifth.end, "from the bar before to the place's end")
        XCTAssertEqual(session.score.selectionModel.selection, fifth, "the place itself unchanged")

        let ninth = try place(9...10, in: session)
        choose(ninth, in: session, replaces: true)
        let eighth = try place(8...8, in: session)
        XCTAssertEqual(session.player.selection, eighth.onset..<ninth.end, "the switch applies to the new place")
        XCTAssertEqual(session.notice?.text, session.text.format("polkaPiece.newPlace", "9–10"))
        XCTAssertEqual(session.notice?.detail, session.text.format("polkaPiece.newPlace.more.lead.stopped", "8–10"),
                       "the cursor is at the bar before, and the notice says so, not «at its start»")

        session.toggleLeadBar()
        XCTAssertEqual(session.player.selection, ninth.onset..<ninth.end, "off: the place alone again")
    }

    /// «+1 перед местом» leaves a ramp going (requirement 4.9, E-ramp-4): only what sounds of its place changed.
    func testTheLeadBarLeavesTheRampGoing() async throws {
        let session = try await loaded()
        defer {
            session.player.shutdown()
            _ = MusicCore.close(piece: session.piece.id)
        }
        choose(try place(5...6, in: session), in: session)
        session.setRamp(true)
        session.closeNotice()
        session.toggleLeadBar()
        XCTAssertEqual(session.player.tempo.ramp?.passage, session.player.selection, "it counts the rounds of what sounds now")
        session.toggleLeadBar()
        XCTAssertNotNil(session.player.tempo.ramp)
        XCTAssertNil(session.notice, "nothing says it stopped")
    }

    /// Another place ends a ramp, and that is said (behaviour, «ускорение по кругу»): the arrow's notice of the new place
    /// takes the place of «Ускорение остановилось» at once, so it says it too.
    func testTheArrowsNoticeSaysTheRampStopped() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let session = kit.session
        let (first, second) = (PhrasePlace(unit: kit.units[0]), PhrasePlace(unit: kit.units[1]))
        session.phrases.choose(first)
        await until { session.player.selection == first.span }
        session.setRamp(true)
        session.closeNotice()

        session.phrases.arrows.go(after: true)
        await until { session.player.selection == second.span && session.notice?.bringsBack == true }
        XCTAssertNil(session.player.tempo.ramp)
        let stopped = session.text.format("polkaPiece.rampStopped", PolkaTempoWords(session.text, session.player.tempo.reading).number(session.player.tempo.share)) + "."
        XCTAssertEqual(session.notice?.detail, [session.text["polkaPiece.newPlace.more.stopped"], stopped].joined(separator: " "))
        XCTAssertEqual(session.notice?.spoken?.hasSuffix(stopped), true, "VoiceOver hears it")
        session.phrases.arrows.go(after: false)
        await until { session.player.selection == first.span }
        XCTAssertEqual(session.notice?.detail, session.text["polkaPiece.newPlace.more.stopped"], "said once")
    }

    /// The shelf's arrow is a new place wherever the cursor stands: from inside the next phrase it goes to its start too,
    /// told with the way back.
    func testTheArrowTakesTheCursorToThePhrasesStartFromInsideIt() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let session = kit.session
        let (first, second) = (PhrasePlace(unit: kit.units[0]), PhrasePlace(unit: kit.units[1]))
        session.phrases.choose(first)
        await until { session.player.selection == first.span }
        let inside = second.span.lowerBound + 720
        session.player.apply(.place(inside))
        await until { abs(session.player.tick - inside) < 1 }
        session.closeNotice()

        session.phrases.arrows.go(after: true)
        await until { session.player.selection == second.span && abs(session.player.tick - second.span.lowerBound) < 1 }
        XCTAssertEqual(session.player.selection, second.span)
        XCTAssertEqual(session.player.tick, second.span.lowerBound, accuracy: 1)
        XCTAssertEqual(session.notice?.bringsBack, true)
        XCTAssertEqual(session.notice?.cursor ?? -1, inside, accuracy: 1, "the cursor where it stood, for «Вернуть прежнее»")
    }
}
