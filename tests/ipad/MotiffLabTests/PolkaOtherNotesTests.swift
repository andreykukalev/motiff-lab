import XCTest

@testable import MotiffLab

/// The main notes of a piece and the others (#1444; brief 4.13.4, 4.13.5; canvas B-23): a recording's notes opened over them at the same
/// bar and back, with none of the musician's marks, made the main ones with the work kept, and the way back. Over the real music-core and a
/// library of its own: Für Elise with a performance of it heard on its bars, as the scan server answers. The page is the walk's.
@MainActor
final class PolkaOtherNotesTests: OwnLibraryTestCase {
    // MARK: - The piece

    /// Für Elise in the library with the notes of recordings of it, in phrases and with a bookmark, on its screen.
    private func piece(recordings: Int = 1) async throws -> (session: PolkaPieceSession, materials: PolkaPieceMaterials, others: PolkaOtherNotes) {
        let piece = try await example()
        for take in 0..<recordings { try await hear(piece, take: UInt8(take)) }
        KitPiece.markPhrases(of: piece.id)
        let kept = MusicCore.call(piece: piece.id, "bookmark.add", #"{"span": {"onset": 2880, "end": 5760}, "title": "Theme", "now": "2026-12-30T10:00:00Z"}"#)
        XCTAssertNil(facadeObject(kept)?["error"], kept)
        await PieceFileKeeper.shared.settled(piece.id)
        return try await screen(piece)
    }

    private func hear(_ piece: OpenPiece, take number: UInt8) async throws {
        let sources = SourcesController()
        await sources.load(piece: piece.id, file: piece.file)
        let project = try XCTUnwrap(sources.projectId)
        addTeardownBlock { try? FileManager.default.removeItem(at: OriginalSounds.folder(project: project)) }
        let take = folder.appendingPathComponent("take\(number).wav")
        try Data([number, 1, 2, 3, 4, 5, 6, 7]).write(to: take)
        await sources.addRecording(take)
        let recording = try XCTUnwrap(sources.layers.originals.last(where: \.isRecording))
        let midi = try Data(contentsOf: XCTUnwrap(Bundle(for: Self.self).url(forResource: "transkun-fur-elise-played", withExtension: "mid")))
        let heard = HeardRecording(engine: "transkun", milliseconds: 200_000, parts: [(index: 0, midi: midi)])
        let fields = SourcesController.hearFields(heard, original: recording.id, hint: nil, now: "2026-12-30T10:00:00Z",
                                                  frame: FrameChoice(reference: try XCTUnwrap(sources.layers.working)))
        let refused = await sources.keepRecognised(.sourcesNotesHear, SourcesController.Recognised(fields: fields, dropped: nil, toast: ""))
        XCTAssertNil(refused)
    }

    private func screen(_ piece: OpenPiece) async throws -> (session: PolkaPieceSession, materials: PolkaPieceMaterials, others: PolkaOtherNotes) {
        opened.insert(piece.id)
        let session = PolkaPieceSession(piece: piece), materials = PolkaPieceMaterials(piece: piece), others = PolkaOtherNotes()
        session.score.scorePage = RecordingScorePage()
        await session.player.load(piece: piece.id)
        await materials.read()
        others.wire(session, materials)
        return (session, materials, others)
    }

    /// The recording chosen in the pair, and its notes over the main ones.
    private func open(_ materials: PolkaPieceMaterials, _ others: PolkaOtherNotes, take: Int = 0) async throws -> PolkaOtherNotes.Shown {
        let recording = materials.sources.filter { $0.kind == .recording }[take]
        XCTAssertEqual(materials.notes(of: recording), .others)
        materials.choose(recording)
        await until(20) { materials.on == .others(recording.id) }
        XCTAssertEqual(materials.on, .others(recording.id))
        let shown = try XCTUnwrap(others.shown)
        opened.insert(shown.session.piece.id)
        await shown.session.appearedShown()
        return shown
    }

    /// The cursor put at the start of the bar printed `bar`, and told by the player.
    private func stand(_ session: PolkaPieceSession, at bar: Int) async throws -> Double {
        let tick = try XCTUnwrap(PolkaOtherNotes.start(of: bar, in: session.player.barNumbers))
        session.player.apply(.place(tick))
        await until { abs(session.player.tick - tick) < 1 }
        return tick
    }

    private func bar(_ session: PolkaPieceSession, becomes wanted: Int) async -> Int? {
        await until { session.player.barNumber(at: session.player.tick) == wanted }
        return session.player.barNumber(at: session.player.tick)
    }

    private func call(_ piece: Int32, _ call: String) async -> String {
        await MusicCore.run { MusicCore.call(piece: piece, call, "{}") }
    }

    private func phrases(_ piece: Int32) async -> Int {
        PiecePhrases(answer: await call(piece, "phrases"))?.units.count ?? 0
    }

    private func bookmarks(_ piece: Int32) async -> [String] {
        BookmarkShelf(answer: await call(piece, "bookmarks"))?.bookmarks.map(\.title) ?? []
    }

    private func working(_ piece: Int32) async -> String? {
        SourceLayers(answer: await call(piece, "sources.layers"))?.working
    }

    /// The phrases the page of these notes shows once it is drawn.
    private func drawn(_ session: PolkaPieceSession) async -> Int? {
        session.score.scorePage = RecordingScorePage()
        session.score.show(session.piece)
        await session.score.render()
        return session.score.selectionModel.phrases?.units.count
    }

    // MARK: - Looking at them

    func testTheOthersOpenAtTheSameBarWithoutThePhrasesAndTheMainOnesComeBackAtTheirs() async throws {
        let (session, materials, others) = try await piece()
        let marked = await drawn(session)
        XCTAssertEqual(marked, 3)
        _ = try await stand(session, at: 14)

        let shown = try await open(materials, others)
        XCTAssertTrue(shown.session.piece.shownOnly)
        let there14 = await bar(shown.session, becomes: 14)
        XCTAssertEqual(there14, 14)
        let there = await drawn(shown.session)
        XCTAssertNil(there, "the musician's phrases are in the main notes")

        _ = try await stand(shown.session, at: 20)
        materials.showNotes()
        await until { materials.on == .notes }
        let back20 = await bar(session, becomes: 20)
        XCTAssertEqual(back20, 20)
        XCTAssertNil(others.shown)
        let after = await phrases(session.piece.id)
        XCTAssertEqual(after, 3)
    }

    /// The notes of one recording give way to another's at their own bar, though the main ones have a place chosen elsewhere.
    func testOthersGiveWayToOthersAtTheirBar() async throws {
        let (session, materials, others) = try await piece(recordings: 2)
        _ = try await stand(session, at: 14)
        let first = try await open(materials, others)
        _ = try await stand(first.session, at: 30)
        let second = try await open(materials, others, take: 1)
        XCTAssertNotEqual(second.notes.id, first.notes.id)
        let there = await bar(second.session, becomes: 30)
        XCTAssertEqual(there, 30)
    }

    /// The piece left while they open: they come on no screen, and nothing is held.
    func testNotesThatOpenForAScreenThatHasGoneAreNotShown() async throws {
        let (session, materials, others) = try await piece()
        materials.choose(try XCTUnwrap(materials.sources.first { $0.kind == .recording }))
        XCTAssertTrue(materials.onNotes)
        others.screenGone()
        await until(20) { materials.coming == nil }
        XCTAssertNil(materials.coming)
        XCTAssertNil(others.shown)
        XCTAssertEqual(materials.on, .notes)
        // Held to the end: the others open only over a session that is there.
        withExtendedLifetime(session) {}
    }

    func testABarIsFoundByItsNumberElseTheNearestBefore() {
        let bars: [(start: Double, number: Int)] = [(0, 0), (480, 1), (1920, 2), (3360, 5), (4800, 2)]
        XCTAssertEqual(PolkaOtherNotes.start(of: 2, in: bars), 1920, "the first of a number printed twice")
        XCTAssertEqual(PolkaOtherNotes.start(of: 9, in: bars), 4800)
        XCTAssertEqual(PolkaOtherNotes.start(of: -1, in: bars), 0)
        XCTAssertNil(PolkaOtherNotes.start(of: nil, in: bars))
        XCTAssertNil(PolkaOtherNotes.start(of: 1, in: []))
    }

    /// What the line under the top bar says, by how the notes came.
    func testTheLineSaysWhatNotesTheseAreAndWhereMarksGo() {
        let text = UIText(language: "en")
        for (op, count, start) in [("audioRecognition", 0, "You are looking at the notes from the recording: they are approximate."),
                                   ("audioRecognition", 6, "You are looking at the notes from the recording: they are approximate, 6 places wait to be checked."),
                                   ("pdfRecognition", 1, "You are looking at the notes read from the PDF: 1 place waits to be checked."),
                                   ("import", 3, "You are looking at the notes from the file."), ("version", 0, "You are looking at other notes of this piece.")] {
            XCTAssertEqual(PolkaOtherNotesLine.words(op, doubtful: count, text), start + " " + text["polkaPiece.others.can"])
        }
    }

    // MARK: - Made the main ones

    /// The recording's notes made the main ones at bar 14: the piece's number and main notes before, and its screen opened again.
    private func made(by mainNotes: PolkaMainNotes) async throws -> (before: Int32, was: String?, session: PolkaPieceSession, materials: PolkaPieceMaterials) {
        let (session, materials, others) = try await piece()
        let was = await working(session.piece.id)
        let shown = try await open(materials, others)
        XCTAssertTrue(others.mayBecomeMain)
        let tick = try await stand(shown.session, at: 14)
        await others.becomeMain(by: mainNotes)
        let again = try XCTUnwrap(library.piece)
        XCTAssertNotEqual(again.id, session.piece.id, "the piece opened again")
        let landing = try XCTUnwrap(mainNotes.reopening.landing(of: again))
        guard case .again(let at?, let told) = landing else { throw CancellationError() }
        XCTAssertEqual(at, tick, accuracy: 1)
        XCTAssertEqual(landing.landing(again).landing?.tick, at)
        XCTAssertEqual(told.offer, .bringMainBack)
        XCTAssertTrue(told.detail?.contains("1 bookmark") == true, told.detail ?? "nothing told of the work")
        mainNotes.reopening.landed(again)
        XCTAssertNil(mainNotes.reopening.landing(of: again), "once")
        let now = try await screen(again)
        return (session.piece.id, was, now.session, now.materials)
    }

    func testTheOthersMadeMainTakeTheWorkAndTheNotesBeforeAreStillThere() async throws {
        let mainNotes = PolkaMainNotes(reopening: PolkaPieceReopening(library: library))
        let (_, was, session, materials) = try await made(by: mainNotes)
        let id = session.piece.id
        let (now, count, kept) = (await working(id), await phrases(id), await bookmarks(id))
        XCTAssertNotEqual(now, was)
        XCTAssertEqual(count, 3)
        XCTAssertEqual(kept, ["Theme"])
        XCTAssertFalse(mainNotes.making)
        XCTAssertEqual(materials.sources.first { $0.kind == .recording }?.main, true)
        XCTAssertEqual(materials.sources.last?.others?.id, was, "the notes before can be opened")
    }

    /// The way back with nothing done since: the piece is as it was, to the tick.
    func testTheWayBackBringsThePieceBackAsItWas() async throws {
        let mainNotes = PolkaMainNotes(reopening: PolkaPieceReopening(library: library))
        let (_, was, session, _) = try await made(by: mainNotes)
        mainNotes.bringBack(from: session)
        await until(20) { !mainNotes.making && self.library.piece?.id != session.piece.id }
        let back = try XCTUnwrap(library.piece)
        opened.insert(back.id)
        let (now, ends) = (await working(back.id), PiecePhrases(answer: await call(back.id, "phrases"))?.units.map(\.end))
        XCTAssertEqual(now, was)
        XCTAssertEqual(ends, KitPiece.phraseEnds.map(Double.init))
        XCTAssertNil(mainNotes.reopening.landing(of: back))
    }

    /// Work done in the piece since stays: the notes change places once more, and it follows them.
    func testTheWayBackKeepsTheWorkDoneSince() async throws {
        let mainNotes = PolkaMainNotes(reopening: PolkaPieceReopening(library: library))
        let (_, was, session, _) = try await made(by: mainNotes)
        let id = session.piece.id
        let added = await MusicCore.run {
            MusicCore.call(piece: id, "bookmark.add", #"{"span": {"onset": 10560, "end": 12000}, "title": "Since", "now": "2026-12-30T11:00:00Z"}"#)
        }
        XCTAssertNil(facadeObject(added)?["error"], added)
        XCTAssertTrue(PieceEdits.shared.isWorked(id))
        mainNotes.bringBack(from: session)
        await until(20) { !mainNotes.making && self.library.piece?.id != session.piece.id }
        let back = try XCTUnwrap(library.piece)
        opened.insert(back.id)
        let (now, kept) = (await working(back.id), await bookmarks(back.id))
        XCTAssertEqual(now, was)
        XCTAssertEqual(Set(kept), ["Theme", "Since"])
    }

    /// So does a material's new name, given in «Материалы пьесы»: the piece then has other materials than right after the change, so its
    /// file does not come back over the name.
    func testTheWayBackKeepsWhatWasChangedInTheMaterialsSince() async throws {
        let mainNotes = PolkaMainNotes(reopening: PolkaPieceReopening(library: library))
        let (_, was, session, materials) = try await made(by: mainNotes)
        let recording = try XCTUnwrap(materials.layers.originals.first(where: \.isRecording))
        let made = PolkaMainNotes.materials(materials.layers)
        await PolkaMaterialsKeeper(library: library, mainNotes: mainNotes).rename(recording.id, "Slow one", in: materials)
        XCTAssertNotEqual(PolkaMainNotes.materials(materials.layers), made)
        mainNotes.bringBack(from: session)
        await until(20) { !mainNotes.making && self.library.piece?.id != session.piece.id }
        let back = try XCTUnwrap(library.piece)
        opened.insert(back.id)
        let layers = SourceLayers(answer: await call(back.id, "sources.layers"))
        XCTAssertEqual(layers?.working, was)
        XCTAssertEqual(layers?.original(recording.id)?.shown, "Slow one")
    }

    /// The disk refuses the file: nothing is changed, for the piece opened again from it would have lost what is only in music-core.
    func testNothingChangesWhileTheFileCannotBeWritten() async throws {
        let (session, materials, others) = try await piece()
        let was = await working(session.piece.id)
        let shown = try await open(materials, others)
        let place = try XCTUnwrap(session.piece.file).deletingLastPathComponent()
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: place.path)
        addTeardownBlock { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: place.path) }
        let mainNotes = PolkaMainNotes(reopening: PolkaPieceReopening(library: library))
        await others.becomeMain(by: mainNotes)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: place.path)
        let (now, count) = (await working(session.piece.id), await phrases(session.piece.id))
        XCTAssertEqual(library.piece?.id, session.piece.id, "the piece stays open")
        XCTAssertEqual(now, was)
        XCTAssertEqual(count, 3)
        XCTAssertEqual(shown.session.told.notice?.text, session.text["polkaPiece.others.notMade"])
    }

    /// The piece left right after «Вернуть»: its screen writes nothing over the file brought back.
    func testAPieceLeftWhileItIsBroughtBackStaysBroughtBack() async throws {
        let mainNotes = PolkaMainNotes(reopening: PolkaPieceReopening(library: library))
        let (_, was, session, _) = try await made(by: mainNotes)
        let file = try XCTUnwrap(session.piece.file)
        mainNotes.bringBack(from: session)
        library.piece = nil
        var left = false
        session.disappeared { _ in left = true }
        await until(20) { left && !mainNotes.making }
        let again = try await OpenPiece.open(fileName: file.lastPathComponent, data: Data(contentsOf: file), language: "en").get()
        opened.insert(again.id)
        let now = await working(again.id)
        XCTAssertEqual(now, was)
    }

    func testWhatFollowedTheMusicIsToldOnALineOfItsOwn() {
        let told = PolkaMainNotes.told("These are the main notes now: take.wav · moved with their bars: 1 bookmark · kept: 1")
        XCTAssertEqual(told.text, "These are the main notes now: take.wav")
        XCTAssertEqual(told.detail, "Moved with their bars: 1 bookmark · kept: 1")
        XCTAssertNil(PolkaMainNotes.told("These are the main notes now: take.wav").detail)
    }

    // MARK: - Removing them

    /// «Удалить эти ноты…» (B-124): the piece stays open, its recording has no notes to open, and the panel has their way back.
    func testOtherNotesRemovedLeaveThePieceAsItIsAndComeBackFromThePanel() async throws {
        let (session, materials, _) = try await piece()
        let reopening = PolkaPieceReopening(library: library)
        let keeper = PolkaMaterialsKeeper(library: library, mainNotes: PolkaMainNotes(reopening: reopening))
        let notes = try XCTUnwrap(materials.sources.compactMap(\.others).first)
        XCTAssertTrue(materials.mayRemove(notes))
        await keeper.remove(notes, from: materials)
        XCTAssertEqual(library.piece?.id, session.piece.id, "not opened again")
        XCTAssertEqual(keeper.told?.offer, .bringMaterialBack)
        XCTAssertTrue(materials.sources.allSatisfy { $0.others == nil })
        let removed = try XCTUnwrap(materials.layers.removedNotes.first)
        XCTAssertEqual(removed.id, notes.id)
        XCTAssertEqual(materials.name(of: removed), materials.name(of: notes))
        keeper.bringBack(removed, in: materials)
        await until(10) { materials.layers.removedNotes.isEmpty }
        XCTAssertEqual(materials.sources.compactMap(\.others?.id), [notes.id])
        let after = await phrases(session.piece.id)
        XCTAssertEqual(after, 3)
    }

    /// #1496: other notes become the main ones just as those removed before are brought back: both are done, one after the other, and the
    /// pages that go are not written on again in between.
    func testNotesMadeMainAndNotesBroughtBackAtOnceAreBothKept() async throws {
        let (session, materials, _) = try await piece(recordings: 2)
        PieceFileKeeper.shared.keep(session.piece, with: session.score.stylus)
        let reopening = PolkaPieceReopening(library: library)
        let mainNotes = PolkaMainNotes(reopening: reopening), keeper = PolkaMaterialsKeeper(library: library, mainNotes: mainNotes)
        let others = materials.sources.compactMap(\.others)
        XCTAssertEqual(others.count, 2)
        let (wanted, removed) = (try XCTUnwrap(others.first), try XCTUnwrap(others.last))
        await keeper.remove(removed, from: materials)
        XCTAssertEqual(library.piece?.id, session.piece.id)
        XCTAssertFalse(session.score.ink.rests)

        let made = Task { await mainNotes.make(wanted, of: session) }
        await until { mainNotes.making }
        keeper.bringBack()
        let done = await made.value
        XCTAssertTrue(done)
        XCTAssertTrue(session.score.ink.rests, "the notes before are no more")
        let again = try XCTUnwrap(library.piece)
        opened.insert(again.id)
        XCTAssertNotEqual(again.id, session.piece.id)
        let now = PolkaPieceMaterials(piece: again)
        for _ in 0..<100 where !now.layers.notes.contains(where: { $0.id == removed.id }) {
            try await Task.sleep(for: .milliseconds(100))
            await now.read()
        }
        XCTAssertEqual(now.layers.working, wanted.id)
        XCTAssertTrue(now.layers.notes.contains { $0.id == removed.id })
        XCTAssertEqual(library.piece?.id, again.id, "the piece stays")
    }
}
