import XCTest

@testable import MotiffLab

/// What the musician does in an open piece is in its file with no way out of the piece (the 1.25 breakage test: an app
/// closed from its window never went to the background, and everything since the piece opened was gone). «Killed» here is
/// the file opened anew while the session that worked on it is told nothing: neither that its screen goes nor that the
/// app is left.
@MainActor
final class PolkaPieceKeptAtOnceTests: XCTestCase {
    private var kit: OpenedKitSession?

    override func tearDown() async throws {
        kit?.close()
        kit = nil
        try await super.tearDown()
    }

    private func opened() async throws -> (session: PolkaPieceSession, units: [PhraseUnit], file: URL) {
        let kit = try await OpenedKitSession.open()
        self.kit = kit
        return (kit.session, kit.units, try XCTUnwrap(kit.session.piece.file))
    }

    /// music-core's answer to `reading` on the piece as its file has it now.
    private func killed(_ file: URL, _ reading: [String]) async throws -> [String] {
        let data = try Data(contentsOf: file)
        let piece = try await OpenPiece.open(fileName: file.lastPathComponent, data: data, language: "ru").get()
        defer { _ = MusicCore.close(piece: piece.id) }
        return await Self.answers(piece.id, reading)
    }

    private static func answers(_ piece: Int32, _ reading: [String]) async -> [String] {
        await MusicCore.run { reading.map { MusicCore.call(piece: piece, $0, "{}") } }
    }

    /// Where the file says the piece was left.
    private func left(_ file: URL) async throws -> ResumePlace? {
        ResumePlace(answer: try await killed(file, ["resume"])[0])
    }

    /// The file written after `before`, at most five seconds.
    private func written(_ file: URL, after before: Data) async {
        await until { (try? Data(contentsOf: file)) != before }
    }

    /// Follows where the musician is, as the screen does once the piece is back where it was left.
    private func follow(_ session: PolkaPieceSession) {
        session.offers.asLeft.point.follow { [weak session] in session?.leavingNow() }
    }

    /// `place` chosen and in the file as the place the piece is left at.
    private func choose(_ place: PhrasePlace, in session: PolkaPieceSession, _ file: URL) async throws {
        let before = try Data(contentsOf: file)
        session.phrases.choose(place)
        await until { session.phrases.place == place && session.player.selection == place.span }
        await written(file, after: before)
        let left = try await left(file)
        XCTAssertEqual(left?.passage, place.span, "the place is in the file soon after it was chosen")
    }

    func testAPhrasesBoundaryIsInTheFileThoughTheAppIsKilledRightAfterIt() async throws {
        let (session, _, file) = try await opened()
        let before = try Data(contentsOf: file)
        let done = await session.score.phraseSigns.editPhrases(#"{"start": 14400}"#)
        XCTAssertTrue(done)
        await written(file, after: before)
        let phrases = PiecePhrases(answer: try await killed(file, ["phrases"])[0])
        XCTAssertEqual(phrases?.units.count, 4, "the new phrase is in the file")
        XCTAssertEqual(phrases?.state, session.score.selectionModel.phrases?.state)
    }

    /// The phrases' Undo is an edit as any other.
    func testAnUndoneBoundaryIsGoneFromTheFileToo() async throws {
        let (session, _, file) = try await opened()
        await session.score.phraseSigns.editPhrases(#"{"start": 14400}"#)
        await PieceFileKeeper.shared.settled(session.piece.id)
        let before = try Data(contentsOf: file)
        let undone = await session.score.phraseSigns.stepPhraseEdit(redo: false)
        XCTAssertTrue(undone)
        await written(file, after: before)
        let phrases = PiecePhrases(answer: try await killed(file, ["phrases"])[0])
        XCTAssertEqual(phrases?.units.count, 3)
    }

    /// Another piece opened over this one closes it in music-core: a change made just before is written first.
    func testAChangeMadeJustBeforeAnotherPieceTakesTheScreenIsInTheFile() async throws {
        let (session, _, file) = try await opened()
        await session.score.phraseSigns.editPhrases(#"{"start": 14400}"#)
        await ClosedPieces.close(session.piece.id)
        let phrases = PiecePhrases(answer: try await killed(file, ["phrases"])[0])
        XCTAssertEqual(phrases?.units.count, 4)
    }

    /// While the notes sound the cursor is kept only now and then, so another piece opened over this one asks for it first;
    /// the screen, going after that, still tells the library the file was written.
    func testAnotherPieceOpenedWhileTheNotesSoundKeepsTheCursorAndTheSpeed() async throws {
        let (session, units, file) = try await opened()
        follow(session)
        let second = PhrasePlace(unit: units[1])
        try await choose(second, in: session, file)
        try await Task.sleep(for: ResumePlace.settled * 2)
        session.play()
        await until { session.player.state == .playing && session.player.tick > second.span.lowerBound + 480 }
        session.player.tempoPercent = 70
        await ClosedPieces.close(session.piece.id)
        let there = try await left(file)
        XCTAssertGreaterThan(there?.at ?? 0, second.span.lowerBound + 400, "where the sound was")
        XCTAssertEqual(there?.tempoPercent, 70)
        await leave(session)
    }

    func testEveryKindOfChangeIsWrittenAsItIsMade() async throws {
        let (session, _, file) = try await opened()
        let id = session.piece.id
        let place = #""span": {"onset": 2880, "end": 5760}"#
        let now = #""now": "2026-12-23T10:00:00Z""#
        let changes = [
            ("phrases.edit", #"{"start": 14400}"#),
            ("labels.edit", #"{"add": {"place": {"onset": 2880, "end": 5760}, "name": "сексты"}, \#(now)}"#),
            ("fingering.set", #"{"fingers": [{"noteId": "n_0001", "finger": 4}]}"#),
            ("ink.add", #"{"strokes": [{"id": "s1", "tool": "pen", "colour": "carmine", "size": 2, "bar": 1, "u": 0.1, "v": 0.2, "points": [0, 0, 0.5, 1, 1, 0.5], "pressure": 0.5}]}"#),
            ("highlight.add", #"{\#(place), "colour": "carmine"}"#),
            ("note.add", #"{\#(place), "text": "Легче большим", \#(now)}"#),
            ("bookmark.add", #"{\#(place), "title": "Тема", \#(now)}"#),
            ("tempo.set", #"{"perMinute": 90}"#),
            ("lines.set", #"{"choice": "bars", "barsInLine": 4}"#),
            ("path.step", #"{\#(place), "door": "listen", \#(now)}"#),
            ("settings.override", #"{"id": "layers.ink", "value": "off"}"#),
            ("project.metadata", #"{"title": "К Элизе"}"#),
        ]
        for (call, request) in changes {
            let before = try Data(contentsOf: file)
            let answer = await MusicCore.run { MusicCore.call(piece: id, call, request) }
            XCTAssertNil(facadeObject(answer)?["error"], "\(call): \(answer.prefix(200))")
            await written(file, after: before)
            XCTAssertNotEqual(try Data(contentsOf: file), before, "\(call) is in the file")
        }
        // The lines chosen are laid out, as the screen does and as opening the file does; their pages with them.
        _ = await MusicCore.run { Engraver.engrave(piece: id, title: "К Элизе") }
        await PieceFileKeeper.shared.settled(id)
        let reading = ["phrases", "labels", "marks", "bookmarks", "tempo", "lines", "path", "settings"]
        let (there, here) = (try await killed(file, reading), await Self.answers(id, reading))
        for (name, answers) in zip(reading, zip(there, here)) { XCTAssertEqual(answers.0, answers.1, "\(name) as the open piece has it") }
    }

    func testAPieceDeletedFromItsDetailsIsNotWrittenBack() async throws {
        let (session, _, file) = try await opened()
        PieceFileKeeper.discard(piece: session.piece.id)
        try FileManager.default.removeItem(at: file)
        await session.score.phraseSigns.editPhrases(#"{"start": 14400}"#)
        await PieceFileKeeper.shared.settled(session.piece.id)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    // MARK: - Where the piece was left

    func testThePlaceTheCursorTheSpeedAndTheHandAreInTheFileSoonAfterTheyChange() async throws {
        let (session, units, file) = try await opened()
        follow(session)
        let second = PhrasePlace(unit: units[1])
        try await choose(second, in: session, file)
        let before = try Data(contentsOf: file)
        let cursor = second.span.lowerBound + 720
        session.player.tempoPercent = 70
        session.player.sound.hands = .left
        session.player.apply(.cycle)
        session.player.apply(.place(cursor))
        await until { abs(session.player.tick - cursor) < 1 }
        await written(file, after: before)
        // The last of the changes may be the next write's.
        try await Task.sleep(for: ResumePlace.settled * 2)
        await PieceFileKeeper.shared.settled(session.piece.id)
        let there = try await left(file)
        XCTAssertEqual(there?.passage, second.span)
        XCTAssertEqual(there?.at ?? 0, cursor, accuracy: 1)
        XCTAssertEqual(there?.tempoPercent, 70)
        XCTAssertEqual(there?.hands, .left)
        XCTAssertEqual(there?.loop, false)
    }

    /// While the notes sound the cursor always moves, so it is kept only now and then; a pause keeps it at once.
    func testAPauseKeepsTheCursorAndThePlayingDoesNotWriteAllTheTime() async throws {
        let (session, units, file) = try await opened()
        follow(session)
        let second = PhrasePlace(unit: units[1])
        try await choose(second, in: session, file)
        try await Task.sleep(for: ResumePlace.settled * 2)
        await PieceFileKeeper.shared.settled(session.piece.id)
        let before = try Data(contentsOf: file)
        session.play()
        await until { session.player.state == .playing && session.player.tick > second.span.lowerBound + 480 }
        XCTAssertEqual(try Data(contentsOf: file), before, "nothing is written while it has just begun to sound")
        session.play()
        await until { session.player.state == .stopped }
        await written(file, after: before)
        let there = try await left(file)
        XCTAssertGreaterThan(there?.at ?? 0, second.span.lowerBound + 400, "where the sound stopped")
    }

    /// However long the notes sound with no pause, the file is never far behind them.
    func testTheCursorIsKeptNowAndThenWhileTheNotesSound() async throws {
        let (session, units, file) = try await opened()
        follow(session)
        try await choose(PhrasePlace(unit: units[1]), in: session, file)
        try await Task.sleep(for: ResumePlace.settled * 2)
        await PieceFileKeeper.shared.settled(session.piece.id)
        let before = try Data(contentsOf: file)
        session.play()
        await until { session.player.state == .playing }
        try await Task.sleep(for: ResumePlace.whileSounding)
        await written(file, after: before)
        XCTAssertEqual(session.player.state, .playing)
        XCTAssertNotEqual(try Data(contentsOf: file), before)
    }

    /// Bars of the chosen place heard alone to their end (an assistant's «Сыграть») change nothing of where the piece was
    /// left: the player stops before the repeat and the cursor are put back.
    func testBarsHeardAloneToTheirEndDoNotChangeWhereThePieceWasLeft() async throws {
        let (session, units, file) = try await opened()
        follow(session)
        let second = PhrasePlace(unit: units[1])
        try await choose(second, in: session, file)
        try await Task.sleep(for: ResumePlace.settled * 2)
        let start = second.span.lowerBound
        let heard = PolkaHeardAlone<String>(player: session.player)
        heard.wire()
        let note = PlaybackNote(onset: start, duration: 240, pitch: 60, velocity: 64)
        heard.press("bar", over: start..<start + 480) { [[note]] }
        await until { heard.sounding != nil && session.player.state == .playing }
        await until { heard.sounding == nil && session.player.state == .stopped }
        XCTAssertNil(heard.sounding, "heard to the end")
        try await Task.sleep(for: ResumePlace.settled * 2)
        await PieceFileKeeper.shared.settled(session.piece.id)
        let there = try await left(file)
        XCTAssertEqual(there?.passage, second.span)
        XCTAssertEqual(there?.at ?? 0, start, accuracy: 1)
        XCTAssertEqual(there?.loop, true)
    }

    func testAnAppNoLongerActiveKeepsWhereThePieceIs() async throws {
        let (session, units, file) = try await opened()
        follow(session)
        let second = PhrasePlace(unit: units[1])
        session.phrases.choose(second)
        await until { session.phrases.place == second && session.player.selection == second.span }
        let before = try Data(contentsOf: file)
        session.scenePhaseChanged(.inactive)
        await written(file, after: before)
        let there = try await left(file)
        XCTAssertEqual(there?.passage, second.span, "a window left in view may be closed from there")
    }

    /// The place a label's walk came to is not where the piece was left (kit «Метки приёмов»), however long it is held.
    func testALabelsWalkDoesNotChangeWhereThePieceWasLeft() async throws {
        let (session, units, file) = try await opened()
        follow(session)
        let own = PhrasePlace(unit: units[0])
        try await choose(own, in: session, file)
        let span = PhrasePlace(unit: units[1]).span
        let place = LabelPlaceRef(project: "kit", onset: Int(span.lowerBound), end: Int(span.upperBound), at: "2026-12-14T09:00:00Z")
        await session.labels.arrive(at: PolkaLabelWalk(label: "сексты", order: .pieces, place: place))
        XCTAssertNotNil(session.labels.heldWalk)
        try await Task.sleep(for: ResumePlace.settled * 2)
        session.scenePhaseChanged(.inactive)
        await session.offers.asLeft.point.allKept()
        await PieceFileKeeper.shared.settled(session.piece.id)
        let there = try await left(file)
        XCTAssertEqual(there?.passage, own.span)
    }

    /// A piece still on its way back to where it was left keeps nothing over it (E-phrase-open-6), and one left while
    /// it opened is not followed after.
    func testAPieceLeftWhileItOpensKeepsNothing() async throws {
        let kit = try await OpenedKitSession.open(resumed: false)
        self.kit = kit
        let place = PhrasePlace(unit: kit.units[2]).span
        await kit.leave(passage: place, at: place.lowerBound)
        kit.session.scenePhaseChanged(.inactive)
        await kit.session.offers.asLeft.point.allKept()
        await leave(kit.session)
        kit.session.offers.asLeft.point.follow {
            XCTFail("the screen has gone")
            return nil
        }
        let passage = await kit.left()?.passage
        XCTAssertEqual(passage, place)
    }
}
