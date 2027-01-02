import XCTest

@testable import MotiffLab

/// The eye of the top bar (PolkaNotesOnly; canvas NT-10…NT-12; #1445) and what the tools take with no place (PolkaToolsLine; canvas IN-32;
/// #1424) on the kit's piece with its three phrases.
@MainActor
final class PolkaNotesOnlyTests: XCTestCase {
    private var kit: OpenedKitSession?

    override func tearDown() async throws {
        kit?.close()
        kit = nil
        try await super.tearDown()
    }

    private func opened() async throws -> (session: PolkaPieceSession, phrases: [PhrasePlace]) {
        let kit = try await OpenedKitSession.open()
        self.kit = kit
        kit.session.score.rendered = true
        return (kit.session, kit.units.map { PhrasePlace(unit: $0) })
    }

    private func chosen(_ session: PolkaPieceSession) -> Range<Double>? {
        session.score.selectionModel.selection.map { $0.onset..<$0.end }
    }

    // MARK: - The eye

    func testTheEyeTakesNothingOffAndOpensAsAPlaceIsChosen() async throws {
        let (session, phrases) = try await opened()
        let eye = session.sheet.eye
        session.phrases.choose(phrases[0])
        await until { self.chosen(session) == phrases[0].span }
        eye.press()
        XCTAssertTrue(eye.on)
        XCTAssertEqual(chosen(session), phrases[0].span, "the place stays")
        session.tools.panels.hide()
        session.tools.panels.bringBack()
        XCTAssertTrue(eye.on, "the panels are apart from it")
        session.player.apply(.place(phrases[0].span.lowerBound + 480))
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(eye.on, "so is the cursor")
        session.phrases.choose(phrases[1])
        await until { !eye.on }
        XCTAssertFalse(eye.on, "a place chosen is to be seen")
    }

    func testTheEyeOpensForWhatTheMusicianAsksToSee() async throws {
        let (session, _) = try await opened()
        let eye = session.sheet.eye
        let shows: [(String, () -> Void)] = [
            ("the boundary tool", { session.score.phraseSigns.tool = true }),
            ("the trace of the work", { session.tools.trace.show(true) }),
            ("a gesture in the notes", { session.score.paperTapped?(.eyeOpened) }),
        ]
        for (what, show) in shows {
            if !eye.on { eye.press() }
            show()
            await until { !eye.on }
            XCTAssertFalse(eye.on, what)
        }
    }

    // MARK: - The tools' line

    func testAToolWithNoPlaceTakesWhatTheCursorIsInAndFollowsIt() async throws {
        let (session, phrases) = try await opened()
        let line = session.offers.line
        await until { session.player.state == .stopped && session.phrases.atCursor.found == .place(.phrase(phrases[0])) }
        let steps = session.score.selectionModel.steps
        line.need(true)
        await until { self.chosen(session) == phrases[0].span && line.taken == phrases[0].span }
        XCTAssertEqual(chosen(session), phrases[0].span)
        XCTAssertEqual(session.score.selectionModel.steps.done.count, steps.done.count, "no step of the musician's")
        XCTAssertEqual(session.player.tick, 0, accuracy: 1, "the cursor stays")
        session.player.apply(.place(phrases[1].span.lowerBound + 480))
        await until { self.chosen(session) == phrases[1].span }
        XCTAssertEqual(chosen(session), phrases[1].span, "with the tool open it goes to the cursor's")
        line.need(false)
        session.player.apply(.place(phrases[2].span.lowerBound + 480))
        await until { self.chosen(session) == nil }
        XCTAssertNil(chosen(session), "with none open there is no place again")
        XCTAssertNil(line.taken)
    }

    func testHiddenNotesKeepTheLineAndAChosenPlaceIsTheMusicians() async throws {
        let (session, phrases) = try await opened()
        let line = session.offers.line
        let there = await line.take()
        XCTAssertTrue(there)
        session.tools.hiding.hide()
        XCTAssertTrue(session.tools.workInPlace)
        session.player.apply(.place(phrases[1].span.lowerBound + 480))
        await until { line.left }
        XCTAssertEqual(chosen(session), phrases[0].span, "hidden, the notes stay where they are")
        XCTAssertTrue(session.tools.hiding.hidden)
        session.phrases.choose(phrases[2])
        await until { self.chosen(session) == phrases[2].span }
        XCTAssertNil(line.taken)
        line.need(true)
        session.player.apply(.place(0))
        await until { session.player.tick < 1 }
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(chosen(session), phrases[2].span, "the cursor takes no place the musician chose")
    }

    /// «Ритм без высоты» and «Аккорды по кругу» are switched in no place as their boards draw them (B-41, TL-03): the switch takes the line first.
    func testAToolOfAPlaceTakesTheLineFirst() async throws {
        let (session, phrases) = try await opened()
        let tools = session.tools, line = session.offers.line
        line.inPlace { tools.rhythm.soundAlone(true) }
        await until { tools.rhythm.alone }
        XCTAssertTrue(tools.rhythm.alone)
        XCTAssertEqual(chosen(session), phrases[0].span)
        tools.rhythm.soundAlone(false)
        session.score.clearSelection()
        line.inPlace { await tools.chords.begin() }
        await until { tools.chords.on }
        XCTAssertTrue(tools.chords.on, "once the bars it took are read")
        XCTAssertEqual(line.taken, phrases[0].span)
    }

    /// «Выбрано: такты 10–15», «Выбрано: такт 16» (EV-01, TL-03), and by the name the musician gave, «Выбрано: Тема 1–8» (O-03, B-45).
    func testTheToolsSayWhatIsChosenInWords() async throws {
        let (session, phrases) = try await opened()
        let russian = UIText.of("ru"), beats = session.player.barBeats
        XCTAssertEqual(BarSpan(bars: 10...15).written(russian, one: "polkaPiece.tools.chosen.bar", many: "polkaPiece.tools.chosen.bars"), "такты 10–15")
        XCTAssertEqual(BarSpan(bars: 16...16).written(russian, one: "polkaPiece.tools.chosen.bar", many: "polkaPiece.tools.chosen.bars"), "такт 16")
        let bar = try XCTUnwrap(beats.span(bars: 6...6))
        await session.score.select(request: ScoreController.spanRequest(bar.lowerBound, bar.upperBound))
        let some = session.chosenPlace(try XCTUnwrap(session.score.selectionModel.chosen))
        XCTAssertEqual([some.name, some.bars], [session.text.format("polkaPiece.tools.chosen.bar", "6"), ""])
        session.phrases.name(phrases[0], "Тема")
        await until { session.score.selectionModel.phrases?.state.names.isEmpty == false }
        session.phrases.choose(phrases[0])
        await until { self.chosen(session) == phrases[0].span }
        let named = session.chosenPlace(try XCTUnwrap(session.score.selectionModel.chosen))
        XCTAssertEqual(named.name, "Тема")
        XCTAssertTrue(named.handwritten)
        XCTAssertFalse(named.bars.isEmpty)
    }

    /// The review of #1471: the line is selected as a place is, and is none of the musician's.
    func testTheToolsLineIsNoPlaceTheMusicianLeft() async throws {
        let (session, phrases) = try await opened()
        session.phrases.choose(phrases[2])
        await until { self.chosen(session) == phrases[2].span }
        session.score.clearSelection()
        session.player.apply(.place(0))
        let there = await session.offers.line.take()
        XCTAssertTrue(there)
        XCTAssertEqual(chosen(session), phrases[0].span)
        XCTAssertEqual(session.wayBack.leads?.place?.ticks, phrases[2].span, "the way leads to what they took off")
        let left = try XCTUnwrap(session.leavingNow())
        XCTAssertNil(left.passage, "the piece is not left at the line")
        XCTAssertFalse(left.loop)
        session.phrases.choose(phrases[1])
        await until { self.chosen(session) == phrases[1].span }
        XCTAssertNil(session.score.selectionModel.steps.done.last?.before, "Undo goes back to no place")
        XCTAssertEqual(session.wayBack.leads?.place?.ticks, phrases[2].span)
        XCTAssertEqual(session.leavingNow()?.passage, phrases[1].span)
    }

    /// The phrase taken off, with the cursor in it still, is what the tool takes: no way leads to it, and Undo makes it theirs again.
    func testAPhraseTakenOffAndTakenByAToolIsNoWayBack() async throws {
        let (session, phrases) = try await opened()
        session.phrases.choose(phrases[0])
        await until { self.chosen(session) == phrases[0].span }
        session.score.clearSelection()
        XCTAssertEqual(session.wayBack.leads?.place?.ticks, phrases[0].span)
        let there = await session.offers.line.take()
        XCTAssertTrue(there)
        XCTAssertEqual(chosen(session), phrases[0].span)
        XCTAssertNil(session.wayBack.leads)
        session.sheet.eye.press()
        XCTAssertTrue(session.sheet.eye.on)
        session.score.undoSelection()
        await until { session.score.selectionModel.taken == nil }
        XCTAssertFalse(session.sheet.eye.on, "a place of theirs opens the eye")
        XCTAssertEqual(session.score.selectionModel.chosen.map { $0.onset..<$0.end }, phrases[0].span)
    }

    /// The assistant's «Вернуть как было» goes back to what the musician had: no place.
    func testAPlaceChosenOverTheLineGoesBackToNone() async throws {
        let (session, phrases) = try await opened()
        let there = await session.offers.line.take()
        XCTAssertTrue(there)
        let state = PolkaActState(session: session, beside: nil)
        let before = state.now([.place])
        session.phrases.choose(phrases[1])
        await until { self.chosen(session) == phrases[1].span }
        let back = await state.putBack(before.values, cursor: before.cursor)
        XCTAssertTrue(back)
        XCTAssertNil(chosen(session))
    }

    func testTheEyeStaysClosedAsTheToolsLineFollowsTheCursor() async throws {
        let (session, phrases) = try await opened()
        let there = await session.offers.line.take()
        XCTAssertTrue(there)
        session.offers.line.need(true)
        session.sheet.eye.press()
        session.player.apply(.place(phrases[1].span.lowerBound + 480))
        await until { self.chosen(session) == phrases[1].span }
        XCTAssertEqual(chosen(session), phrases[1].span)
        XCTAssertTrue(session.sheet.eye.on, "only the cursor was put")
    }

    func testTheLineIsLetGoAsWhatHeldItEnds() async throws {
        let (session, phrases) = try await opened()
        let there = await session.offers.line.take()
        XCTAssertTrue(there)
        session.tools.hiding.hide()
        session.player.apply(.place(phrases[1].span.lowerBound + 480))
        await until { session.offers.line.left }
        session.tools.hiding.show()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(chosen(session), phrases[0].span, "to be hidden again, it still has its place")
        session.player.apply(.place(phrases[2].span.lowerBound + 480))
        await until { self.chosen(session) == nil }
        XCTAssertNil(chosen(session), "no tool is open, and the cursor is elsewhere")
    }

    func testATakeOverAPdfEndsWhereNothingShowsIt() {
        XCTAssertTrue(PolkaPdfScreen.recordingGoesOn(covered: false, sightReading: false))
        XCTAssertFalse(PolkaPdfScreen.recordingGoesOn(covered: false, sightReading: true))
        XCTAssertFalse(PolkaPdfScreen.recordingGoesOn(covered: true, sightReading: false))
    }

    func testATakenLineSaysItsBarsAndWhere() {
        let text = UIText.of("ru"), line = BarSpan(bars: 6...12)
        let row = PolkaToolsLine.row(at: line, left: false, text)
        XCTAssertEqual([row.name, row.bars], ["Строка 6–12", "где курсор"])
        XCTAssertTrue(row.offered)
        XCTAssertEqual(PolkaToolsLine.row(at: line, left: true, text).bars, "", "the cursor is elsewhere")
        let card = PolkaToolsLine.detail(nil, at: line, left: false, text)
        XCTAssertEqual(card.shown, "строку 6–12, где курсор", "under the tool's name, IN-32")
        XCTAssertEqual(card.spoken, "строку: такты 6–12, где курсор")
        XCTAssertEqual(PolkaToolsLine.detail(nil, at: line, left: true, text).shown, "строку 6–12")
    }
}
