import Combine
import SwiftUI
import XCTest

@testable import MotiffLab

/// The panels put away with a touch of the empty paper and brought back with the next one (kit rules, «Скрыть панели»;
/// brief 4.2.16; canvas PS-13…PS-15): when the page's `blank` counts, what stays as it was, and what brings them back.
/// What on the sheet is empty paper is tests/shared/sheet-taps.test.mjs'.
@MainActor
final class PolkaPanelsAwayTests: XCTestCase {
    private func session() -> PolkaPieceSession {
        let session = PolkaPieceSession(piece: OpenPiece(id: 9_000_790, title: "None", pages: [], timemap: ""))
        session.score.scorePage = RecordingScorePage()
        session.wire()
        return session
    }

    func testATouchOfThePaperHidesThePanelsAndTheNextBringsThemBack() {
        let session = session()
        XCTAssertFalse(session.tools.panels.away, "a piece opens with its panels")
        var told = 0
        let watching = session.objectWillChange.sink { told += 1 }
        defer { watching.cancel() }
        session.score.handle(.blank)
        XCTAssertTrue(session.tools.panels.away)
        session.score.handle(.blank)
        XCTAssertFalse(session.tools.panels.away)
        XCTAssertEqual(told, 0, "the session is not told: only the frame round the notes is drawn again")
    }

    /// BP-11: the page is told that the panels went and that they are back, once its notes show, so it cuts no system meanwhile.
    func testThePageIsToldToShowWholeSystemsWhileThePanelsAreAway() async throws {
        let page = RecordingScorePage()
        var told: [Bool] = []
        page.called = { command, argument in
            if command == .onlyWholeLines, let on = (argument as? [String: Any])?["on"] as? Bool { told.append(on) }
        }
        let session = session()
        session.score.scorePage = page
        session.tools.panels.hide()
        for (happens, answer) in [({ session.score.shown = true }, [true]), ({ session.tools.panels.bringBack() }, [true, false])] {
            happens()
            for _ in 0..<50 where told != answer { try await Task.sleep(for: .milliseconds(20)) }
            XCTAssertEqual(told, answer)
        }
    }

    /// BP-01: what lies on top closes with the first touch, one thing at a time, and the panels go with the next.
    func testWhatLiesOnTopClosesBeforeThePanels() {
        let session = session()
        let panels = session.tools.panels
        var open: PolkaPieceScreen.Panel? = .place
        let place = Binding(get: { open }, set: { open = $0 }).place
        panels.onTop = [session.strip.takeClosing, PolkaPanelsFollow.closing(session.tools.trace), PolkaPanelsFollow.closing(place)]
        session.score.handle(.blank)
        XCTAssertNil(open)
        XCTAssertFalse(panels.away, "the place's panel alone")

        session.strip.take(.touch)
        session.strip.touchBegan(beside: true)
        session.score.handle(.blank)
        XCTAssertFalse(session.strip.isOpen)
        XCTAssertFalse(panels.away, "the strip alone")
        session.strip.touchBegan(beside: true)
        session.score.handle(.blank)
        XCTAssertTrue(panels.away)

        session.score.handle(.blank)
        open = .tools
        session.score.handle(.blank)
        XCTAssertTrue(panels.away, "another panel goes with the rest")
        XCTAssertEqual(open, .tools, "and is open when they are back")
    }

    /// The strip closed by the touch that put a PDF over the notes: the first touch of its page hides the panels.
    func testTheTouchThatLeftTheNotesIsNotThePdfs() {
        let session = session()
        session.tools.panels.onTop = [session.strip.takeClosing]
        session.strip.take(.touch)
        session.strip.touchBegan(beside: true)
        session.strip.leftScreen()
        PolkaPdfSession(over: session).paperTouched()
        XCTAssertTrue(session.tools.panels.away)
    }

    /// The strip the piece opened with stays until a choice, so one touch leaves the notes alone (Andrei, 24 December).
    func testAPieceJustOpenedHidesAllWithOneTouch() {
        let session = session()
        session.tools.panels.onTop = [session.strip.takeClosing]
        session.strip.take(.pieceOpened)
        session.strip.touchBegan(beside: true)
        session.score.handle(.blank)
        XCTAssertTrue(session.tools.panels.away)
    }

    /// BP-01: with the keyboard up the touch puts it away and leaves the panel with what was typed in it.
    func testTheKeyboardGoesBeforeThePanels() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 834, height: 1_194))
        window.windowScene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let field = UITextField(frame: CGRect(x: 0, y: 0, width: 200, height: 44))
        window.addSubview(field)
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let session = session()
        XCTAssertTrue(field.becomeFirstResponder())
        field.text = "half a question"
        let press = { _ = Typing.shared.gestureRecognizer(UITapGestureRecognizer(), shouldReceive: UITouch()) }
        press()
        session.score.handle(.blank)
        XCTAssertFalse(field.isFirstResponder)
        XCTAssertEqual(field.text, "half a question")
        XCTAssertFalse(session.tools.panels.away)
        press()
        session.score.handle(.blank)
        XCTAssertTrue(session.tools.panels.away)
    }

    func testThePanelsGoingLeaveTheChosenPlaceAndTheSoundAsTheyAre() {
        let session = session()
        let place = ScoreSelection(onset: 1920, end: 3840, firstBar: 2, lastBar: 2)
        session.score.selectionModel.answered(place)
        let (sound, repeated) = (session.player.state, session.player.cycle)
        session.score.handle(.blank)
        XCTAssertEqual(session.score.selectionModel.selection, place)
        XCTAssertEqual(session.player.state, sound)
        XCTAssertEqual(session.player.cycle, repeated)
    }

    func testATapInABarOfTheNotesNeverHidesThePanels() {
        let session = session()
        session.score.selectionModel.answered(ScoreSelection(onset: 1920, end: 3840, firstBar: 2, lastBar: 2))
        session.score.handle(.bar(start: 0, end: 1920))
        XCTAssertFalse(session.tools.panels.away)
    }

    /// BP-02: the bars an answer ringed go with its panel and are ringed again with it.
    func testAnAnswersBarsGoAndComeWithIt() {
        let session = session()
        let bars = Fact.Place(label: "", onset: 0, end: 3840, noteIds: [])
        session.score.highlight([bars], scroll: false)
        let assistant = PolkaPieceAssistant(session)
        let shown = assistant.hideShown()
        XCTAssertTrue(session.score.ringed.isEmpty)
        assistant.bringBackShown(shown)
        XCTAssertEqual(session.score.ringed.map(\.end), [3840])
    }

    /// BP-08: with the panels away an answer to the musician shows, and what the app tells by itself waits for them.
    func testWhatTheAppTellsByItselfWaitsForThePanels() async throws {
        let told = PolkaTold()
        let (answer, own) = (PolkaSessionNotice(text: "answer", bringsBack: true), PolkaSessionNotice(text: "own", waits: true))
        told.panels(away: true)
        told.show(answer)
        XCTAssertEqual(told.notice, answer)
        told.close()
        told.show(own)
        XCTAssertNil(told.notice)
        told.panels(away: false)
        XCTAssertEqual(told.notice, own)
        told.panels(away: true)
        XCTAssertNil(told.notice, "it goes with the panels and waits again")
        told.show(answer)
        told.panels(away: false)
        XCTAssertEqual(told.notice, answer, "the answer first")
        told.close()
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(told.notice, own)
    }

    /// BP-08: a take that failed is told over the clean paper, and with the panels there only in its own panel.
    func testAFailedTakeIsToldWithThePanelsAway() async {
        WalkMicrophone.asked = SilentMicrophone()
        defer { WalkMicrophone.asked = nil }
        for away in [false, true] {
            let session = session()
            if away { session.score.handle(.blank) }
            let refused = await session.tools.takes.run.start()
            XCTAssertNil(refused)
            session.tools.takes.toggleRecording()
            XCTAssertEqual(session.tools.takes.problem, .failed)
            XCTAssertEqual(session.notice?.text, away ? session.text["polkaPiece.takes.problem.failed"] : nil)
        }
    }

    /// Sight-reading shows neither the panel of the takes nor the sign, so the microphone never goes on there (#1298).
    func testSightReadingEndsATakeBeingRecorded() async {
        WalkMicrophone.asked = PretendedMicrophone()
        defer {
            WalkMicrophone.asked = nil
            PageViewModel.shared.choose(concert: false)
        }
        let session = session()
        let refused = await session.tools.takes.run.start()
        XCTAssertNil(refused)
        session.score.handle(.blank)
        XCTAssertTrue(session.tools.takes.recording, "the panels going leave the take as it is")
        session.startSightReading()
        XCTAssertFalse(session.tools.takes.recording)
    }

    /// Test 8 of 1.26: a tool of the pencil has the sheet to itself, so a touch of the margin puts nothing away.
    func testWithAToolOfThePencilOnThePaperDoesNothing() {
        let session = session()
        session.score.phraseSigns.tool = true
        session.score.handle(.blank)
        XCTAssertFalse(session.tools.panels.away, "the boundary's tool")
        session.score.phraseSigns.tool = false
        session.score.fingering.model.take(.tool)
        session.score.handle(.blank)
        XCTAssertFalse(session.tools.panels.away, "the fingers'")
        session.score.fingering.model.take(nil)
        session.score.handle(.blank)
        XCTAssertTrue(session.tools.panels.away)
    }

    /// With «Only draw with Apple Pencil» the finger does not write, so its touch hides the capsule with the rest (BP-03).
    func testTheCapsuleGoesWhereOnlyThePencilWrites() {
        for tool in [PolkaPencilTool.boundary, .fingers] {
            XCTAssertTrue(PolkaPencil.takesPaper(tool, pencilOnly: false))
            XCTAssertFalse(PolkaPencil.takesPaper(tool, pencilOnly: true))
        }
        XCTAssertFalse(PolkaPencil.takesPaper(nil, pencilOnly: false))
    }

    /// Test 9 of 1.26: put away without the paper, and back by Esc or Cmd+., which are the notes' own keys again after.
    func testEscapeBringsThePanelsBackAndIsNoKeyOfTheNotesOtherwise() throws {
        let session = session()
        let view = try XCTUnwrap(session.score.webView as? TurningWebView)
        XCTAssertFalse(view.leaves())
        session.tools.panels.hide()
        XCTAssertTrue(session.tools.panels.away)
        XCTAssertTrue(view.leaves())
        view.left()
        XCTAssertFalse(session.tools.panels.away)
        XCTAssertFalse(view.leaves())
    }

    /// E-paper-12: in sight-reading Esc and Cmd+. leave that first, and the panels put away before it only after.
    func testEscapeLeavesSightReadingBeforeItBringsThePanelsBack() throws {
        let session = session()
        let view = try XCTUnwrap(session.score.webView as? TurningWebView)
        defer { PageViewModel.shared.choose(concert: false) }
        session.tools.panels.hide()
        session.startSightReading()
        session.score.showConcert(true)
        XCTAssertTrue(view.leaves())
        view.left()
        XCTAssertFalse(PageViewModel.shared.concert, "sight-reading left")
        XCTAssertTrue(session.tools.panels.away, "the panels still away")
        session.score.showConcert(false)
        view.left()
        XCTAssertFalse(session.tools.panels.away)
    }

    /// The panels put away in «Ещё» while a tool of the pencil is on: a touch of the paper still brings them back. The
    /// page tells of it with the boundary's tool on too: tests/shared/page-paper-tap.test.mjs.
    func testThePaperBringsThePanelsBackWithAToolOfThePencilOn() {
        let session = session()
        session.score.fingering.model.take(.tool)
        session.tools.panels.hide()
        session.score.handle(.blank)
        XCTAssertFalse(session.tools.panels.away, "the fingers'")
        session.score.fingering.model.take(nil)
        session.score.phraseSigns.tool = true
        session.tools.panels.hide()
        session.score.handle(.blank)
        XCTAssertFalse(session.tools.panels.away, "the boundary's tool")
        session.score.phraseSigns.tool = false
    }

    /// The sheet's actions for VoiceOver and Switch Control (brief 4.2.16): «Показать панели» first while they are away.
    func testTheSheetsActionsBeginWithTheWayBackWhileThePanelsAreAway() {
        let turns: [PolkaSheetElement.Action] = [.nextPage, .previousPage, .chooseBar]
        XCTAssertEqual(PolkaSheetElement.actions(away: true, back: false), [.showPanels] + turns)
        XCTAssertEqual(PolkaSheetElement.actions(away: true, back: true), [.showPanels, .goBack] + turns, "the shelf's button is away too")
        XCTAssertEqual(PolkaSheetElement.actions(away: false, back: true), turns + [.hidePanels])
        XCTAssertEqual(UIText(language: "ru")[PolkaSheetElement.Action.showPanels.name], "Показать панели")
    }

    /// Brief 4.2.16: the line on how to bring them back shows the first time on this iPad, and never again.
    func testTheLineOnThePaperShowsOnce() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaPanelsAwayTests"))
        defer { defaults.removePersistentDomain(forName: "PolkaPanelsAwayTests") }
        XCTAssertTrue(ViewStates.takePaperHint(in: defaults))
        XCTAssertFalse(ViewStates.takePaperHint(in: defaults))
    }

    /// B-70: the touch of the paper is the list's first line, and every line has its words in both languages.
    func testTheListOfTouchesBeginsWithThePaper() {
        XCTAssertEqual(PolkaTouch.allCases.first, .tapPaper)
        XCTAssertEqual(UIText(language: "ru")[PolkaTouch.tapPaper.name], "Касание пустой бумаги")
        XCTAssertEqual(UIText(language: "ru")[PolkaPanelsFollow.said(away: true)], "Панели спрятаны")
        XCTAssertEqual(UIText(language: "en")[PolkaPanelsFollow.said(away: false)], "Panels shown")
    }

    func testARecordingOverTheNotesBringsThePanelsBack() {
        let session = session()
        session.score.handle(.blank)
        session.coverNotes(.recording)
        XCTAssertFalse(session.tools.panels.away)
    }

    /// «Крупно» opens with its panels; there the paper round the notes and round the lanes hides them as anywhere (BP-06).
    func testThePaperOfLargeAndOfTheLanesHidesThePanels() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let session = kit.session
        session.score.shown = true
        let second = PhrasePlace(unit: kit.units[1])
        session.phrases.choose(second)
        for _ in 0..<50 where session.player.selection != second.span { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(session.player.selection, second.span, "a place to show large")
        session.score.handle(.blank)
        XCTAssertTrue(session.tools.panels.away)
        session.tools.rhythm.enter(.notes)
        for _ in 0..<50 where !session.tools.rhythm.open { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(session.tools.rhythm.open)
        XCTAssertFalse(session.tools.panels.away, "back as it opens")
        session.score.handle(.blank)
        XCTAssertTrue(session.tools.panels.away)
        session.tools.rhythm.falling.roll.received([.blank])
        XCTAssertFalse(session.tools.panels.away)
        session.tools.rhythm.falling.roll.received([.blank])
        XCTAssertTrue(session.tools.panels.away)
        XCTAssertTrue(session.tools.rhythm.open, "«Крупно» stays")
    }

    func testOnlyWhatOpensBringsThePanelsBack() {
        XCTAssertTrue(PolkaPanelsFollow.opened([false, false], [false, true]))
        XCTAssertTrue(PolkaPanelsFollow.opened([true, false], [false, true]), "one closed as another opened")
        XCTAssertFalse(PolkaPanelsFollow.opened([true, false], [false, false]), "a panel closed")
        XCTAssertFalse(PolkaPanelsFollow.opened([true, true], [true, true]))
    }
}

/// A microphone that starts and gives nothing back.
@MainActor
private final class SilentMicrophone: TakeMicrophone {
    func prepare() async -> TakeRecorder.Problem? { nil }
    func record(after seconds: Double) -> Bool { true }
    func again() -> Bool { true }
    func cancel() {}
    func stop() -> TakeRecorder.Recorded? { nil }
}
