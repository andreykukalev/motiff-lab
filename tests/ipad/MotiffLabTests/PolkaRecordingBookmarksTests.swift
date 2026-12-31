import XCTest
@testable import MotiffLab

/// The bookmarks of a recording (kit rules, «Запись: участок и закладки»; canvas ZV-29, ZV-32 to ZV-34; decision record 0042) as the
/// recording's session keeps them through music-core: a segment kept by its flag with the name given at its place or not at all, there on
/// the next opening; numbered in the order of the recording, marks among them; one chosen, which starts no sound; its edges moved with the
/// segment's; renamed, deleted and brought back; a piece opened read-only that keeps nothing new; and a recording whose sound is not on
/// this iPad, which still lists what the piece keeps.
@MainActor
final class PolkaRecordingBookmarksTests: RecordingSessionTestCase {
    private typealias Entry = RecordingWorkAnswer.Segment

    /// A bookmark kept at a moment (with no end a mark) with a name.
    @discardableResult
    private func put(_ session: PolkaRecordingSession, _ start: Int, _ end: Int? = nil, name: String? = nil) async throws -> Entry {
        let made = await session.settings.add(start: start, end: end, name: name)
        return try XCTUnwrap(made)
    }

    /// A session with the segment 0:01–0:03 kept as «Theme», which is the segment.
    private func withTheme(_ piece: OpenPiece? = nil) async throws -> (session: PolkaRecordingSession, theme: Entry) {
        let session: PolkaRecordingSession
        if let piece { session = try await ready(piece) } else { session = try await ready() }
        let theme = try await put(session, 1_000, 3_000, name: "Theme")
        session.player.hold(segment: theme.segment)
        return (session, theme)
    }

    /// Test 49, ZV-32: the flag keeps the segment as a bookmark and its name is asked at its place at once; it may stay empty; a name
    /// typed is written, one emptied taken off; the piece's file has it for the next opening without anything else being done.
    func testTheFlagKeepsTheSegmentAndAsksItsNameWhichMayStayEmpty() async throws {
        let opened = try await piece()
        let session = try await ready(opened)
        let (text, bookmarks) = (session.text, session.bookmarks)
        XCTAssertEqual(bookmarks.entries, [])
        XCTAssertNil(bookmarks.keepsNothing)
        session.player.hold(segment: RecordingSegment(start: 1_000, end: nil))
        XCTAssertEqual(bookmarks.flagWaits, text["polkaRecording.segment.endUnset"], "its end is still open")
        session.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        XCTAssertNil(bookmarks.flagWaits)
        XCTAssertNil(bookmarks.current)

        bookmarks.toggle()
        await until { bookmarks.naming != nil }
        let made = try XCTUnwrap(bookmarks.naming)
        XCTAssertEqual([made.startMs, made.endMs], [1_000, 3_000])
        XCTAssertEqual(bookmarks.current?.id, made.id, "the segment is the bookmark")
        XCTAssertEqual(session.placeWords?.mark, "1")
        XCTAssertNil(session.notice, "the field at its place says it")
        bookmarks.name("  ")
        XCTAssertNil(bookmarks.naming)
        XCTAssertNil(bookmarks.entries.first?.name)

        bookmarks.rename(made)
        XCTAssertEqual(bookmarks.naming?.id, made.id)
        bookmarks.name(" дальше ")
        await until { bookmarks.current?.name == "дальше" }
        XCTAssertEqual(session.placeWords?.mark, "1 дальше")
        let span = session.span(from: 1_000, to: 3_000)
        XCTAssertEqual(bookmarks.touchWords(of: try XCTUnwrap(bookmarks.current)),
                       text.format("polkaRecording.saved.choose", text.format("polkaRecording.saved.described", "1 дальше", span)))
        bookmarks.rename(try XCTUnwrap(bookmarks.current))
        bookmarks.name("")
        await until { bookmarks.current?.name == nil }
        XCTAssertNil(bookmarks.current?.name, "an emptied name is taken off")
        bookmarks.rename(try XCTUnwrap(bookmarks.current))
        bookmarks.name("Bridge")
        await until { bookmarks.current?.name == "Bridge" }
        session.disappeared()

        let again = try await ready(reopened(try XCTUnwrap(opened.file)))
        defer { again.disappeared() }
        XCTAssertEqual(again.bookmarks.entries.map(\.name), ["Bridge"], "the piece's file kept it")
        XCTAssertEqual(again.bookmarks.entries.first?.id, made.id)
    }

    /// The flag of a bookmark takes it out, told with the way back; the segment stays.
    func testTheFlagOfABookmarkTakesItOut() async throws {
        let (session, _) = try await withTheme()
        defer { session.disappeared() }
        session.bookmarks.toggle()
        await until { session.bookmarks.entries.isEmpty && session.notice?.bringsBack == true }
        XCTAssertEqual(session.bookmarks.entries, [])
        XCTAssertNil(session.bookmarks.current)
        XCTAssertNotNil(session.wholeSegment, "the segment stays")
    }

    /// Test 50: the numbers go by the recording, not by when a bookmark was made, over segments and marks alike (#1388).
    func testABookmarkSoundingEarlierStandsHigherAndTakesTheEarlierNumber() async throws {
        let (session, theme) = try await withTheme()
        defer { session.disappeared() }
        let (text, bookmarks) = (session.text, session.bookmarks)
        XCTAssertEqual(bookmarks.number(of: theme), 1)
        try await put(session, 0, 900, name: "Upbeat")
        let mark = try await put(session, 1_500)
        try await put(session, 2_000, 3_500, name: "Answer")
        XCTAssertEqual(bookmarks.entries.map(\.name), ["Upbeat", "Theme", nil, "Answer"])
        XCTAssertEqual(bookmarks.number(of: theme), 2)
        XCTAssertEqual(bookmarks.called(mark), "3")
        XCTAssertEqual(bookmarks.touchWords(of: mark),
                       text.format("polkaRecording.saved.goto", text.format("polkaRecording.saved.described", "3", session.exact(1_500))))
    }

    /// Test 50, ZV-34: a bookmark touched is the segment with the cursor at its start and starts no sound; a mark takes the cursor to its
    /// point; a sound that plays goes on from there. A whole segment replaced that was no bookmark has its way back.
    func testABookmarkChosenStartsNoSoundAndAMarkTakesTheCursor() async throws {
        let (session, theme) = try await withTheme()
        defer { session.disappeared() }
        let bookmarks = session.bookmarks
        let mark = try await put(session, 3_500)
        session.toggleCycle()
        session.clearSegment()
        XCTAssertNil(session.notice, "a bookmark taken off is still in the list")

        bookmarks.choose(theme)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000))
        XCTAssertEqual(session.player.heard, 1_000)
        XCTAssertEqual(session.player.state, .stopped, "nothing starts by itself")
        XCTAssertFalse(session.player.cycle, "nor does «Цикл» come on")
        bookmarks.choose(mark)
        XCTAssertEqual(session.player.heard, 3_500)
        XCTAssertEqual(session.player.state, .stopped)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000), "a mark leaves the segment")

        let own = RecordingSegment(start: 200, end: 900)
        session.player.hold(segment: own)
        session.play()
        bookmarks.choose(theme)
        XCTAssertEqual(session.player.state, .playing, "a sound that plays goes on")
        XCTAssertTrue((1_000..<1_500).contains(session.player.heard), "from its start (\(session.player.heard))")
        XCTAssertEqual(session.notice?.bringsBack, true)
        session.play()
        session.bringBack()
        XCTAssertEqual(session.player.segment, own)
    }

    /// Test 50: the bar's arrows go to the bookmark before and after, marks too, from the cursor or from the one chosen.
    func testTheArrowsGoToTheNeighbouringBookmark() async throws {
        let (session, theme) = try await withTheme()
        defer { session.disappeared() }
        let bookmarks = session.bookmarks
        let mark = try await put(session, 3_500)
        session.clearSegment()
        session.place(at: 0)
        XCTAssertNil(bookmarks.neighbour(after: false))
        bookmarks.chooseNeighbour(after: true)
        XCTAssertEqual(bookmarks.current?.id, theme.id)
        session.place(at: 2_000)
        XCTAssertNil(bookmarks.neighbour(after: false), "within the first there is none before it")
        bookmarks.chooseNeighbour(after: true)
        XCTAssertEqual(session.player.heard, mark.startMs)
        XCTAssertNil(bookmarks.neighbour(after: true))
        bookmarks.chooseNeighbour(after: false)
        XCTAssertEqual(session.player.heard, 1_000)
        XCTAssertEqual(session.player.state, .stopped)
    }

    /// Kit rules, «Запись: участок и закладки»: an edge of a bookmark moved, by the finger or by VoiceOver, is the bookmark's edge; one
    /// taken away leaves it. A segment that is no bookmark makes none.
    func testAnEdgeMovedChangesTheBookmark() async throws {
        let opened = try await piece()
        let (session, theme) = try await withTheme(opened)
        let bookmarks = session.bookmarks
        session.beginDraw(.edge(.end), at: 3_000)
        session.draw(to: 3_400, moved: 40)
        XCTAssertEqual(bookmarks.current?.id, theme.id, "the bookmark goes with the finger")
        XCTAssertEqual(bookmarks.entries.first?.endMs, 3_400)
        session.endDraw()
        await until { session.settings.work?.segments.first?.endMs == 3_400 }
        XCTAssertEqual(session.settings.work?.segments.first?.endMs, 3_400)
        XCTAssertEqual(session.settings.work?.segments.first?.name, "Theme")
        XCTAssertEqual(bookmarks.current?.id, theme.id)

        session.beginDraw(.edge(.start), at: 1_000)
        session.draw(to: 1_600, moved: 40)
        session.endDraw(cancelled: true)
        XCTAssertEqual(bookmarks.entries.first?.startMs, 1_000, "taken away: as it was")
        session.edges.nudge(.start, later: true)
        await until { session.settings.work?.segments.first?.startMs == 1_100 }
        XCTAssertEqual(session.settings.work?.segments.first?.startMs, 1_100)

        session.player.hold(segment: RecordingSegment(start: 100, end: 600))
        session.edges.nudge(.end, later: true)
        await session.settings.kept()
        XCTAssertEqual(session.settings.work?.segments.map(\.startMs), [1_100])
        session.disappeared()

        let again = try await ready(reopened(try XCTUnwrap(opened.file)))
        defer { again.disappeared() }
        XCTAssertEqual(again.bookmarks.entries.map { [$0.startMs, $0.endMs] }, [[1_100, 3_400]])
        XCTAssertEqual(again.bookmarks.entries.first?.name, "Theme")
    }

    /// Kit rules, «Сообщение»: a deletion asks nothing and is told with «Вернуть», which puts the bookmark back as it was, under its id.
    func testADeletedBookmarkComesBackFromItsNoticeAsItWas() async throws {
        let (session, theme) = try await withTheme()
        defer { session.disappeared() }
        let bookmarks = session.bookmarks
        let words = bookmarks.described(theme)
        await bookmarks.drop(theme)
        XCTAssertEqual(bookmarks.entries, [])
        XCTAssertEqual(session.notice?.text, session.text["polkaRecording.bookmark.removed"])
        XCTAssertEqual(session.notice?.detail, words)
        XCTAssertEqual(session.notice?.bringsBack, true)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000), "the segment stays")

        session.bringBack()
        await until { bookmarks.entries.count == 1 }
        XCTAssertEqual(bookmarks.entries, [theme])
        XCTAssertNil(session.notice)
    }

    /// A piece a later version saved is opened to read (0026): its bookmarks are there to listen to; one tried is refused and told to the
    /// piece's screen, whose window says why, with no notice beside it and no name asked in vain (NE-34), and its file is not written.
    func testAPieceOpenedReadOnlyShowsItsBookmarksAndKeepsNothingNew() async throws {
        let opened = try await piece()
        let (first, theme) = try await withTheme(opened)
        // Left as `disappeared()` leaves it, and waited for: that writes the file once more, with the time, in its own time.
        first.player.shutdown()
        await first.settings.leave()
        let file = try XCTUnwrap(opened.file)
        try LaterBuild.file(Data(contentsOf: file)).write(to: file)
        var again = try await reopened(file)
        again.file = file
        XCTAssertTrue(again.readOnly)
        let before = try Data(contentsOf: file)
        let session = try await ready(again)
        defer { session.disappeared() }
        let bookmarks = session.bookmarks
        let tries = ReadOnlyTries(of: again.id)
        XCTAssertEqual(bookmarks.entries, [theme])
        bookmarks.choose(theme)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000))
        XCTAssertEqual(tries.count, 0, "listened to")

        session.edges.nudge(.end, later: true)
        await tries.reach(1)
        XCTAssertNil(bookmarks.current, "the edge moved makes a segment of its own")
        XCTAssertNil(bookmarks.flagWaits, "it can be pressed, and says why")
        bookmarks.toggle()
        bookmarks.rename(theme)
        bookmarks.remove(theme)
        await tries.reach(4)
        XCTAssertNil(bookmarks.naming)
        XCTAssertNil(session.notice, "the window alone")
        XCTAssertEqual(bookmarks.entries, [theme])
        await session.settings.save()
        XCTAssertEqual(try Data(contentsOf: file), before)
    }

    /// E-recsaved-15: a recording whose sound is not on this iPad (the piece came by sync, which carries no sound) still lists the
    /// bookmarks the piece keeps, and they can be named and deleted; what needs the sound waits and says for what.
    func testARecordingWhoseSoundIsNotOnThisIPadStillListsWhatThePieceKeeps() async throws {
        let opened = try await piece()
        let (first, theme) = try await withTheme(opened)
        first.disappeared()
        let file = try XCTUnwrap(opened.file)
        try FileManager.default.removeItem(at: OriginalSounds.folder(project: try XCTUnwrap(opened.own?.id)))
        var again = try await reopened(file)
        again.file = file
        let session = PolkaRecordingSession(piece: again, defaults: defaults)
        await session.appeared()
        defer { session.disappeared() }
        let bookmarks = session.bookmarks
        XCTAssertEqual(session.sound, .missing)
        XCTAssertEqual(bookmarks.entries, [theme], "what the piece keeps is read without the sound")
        XCTAssertNil(bookmarks.keepsNothing, "nothing failed to be read")
        XCTAssertEqual(bookmarks.flagWaits, try XCTUnwrap(session.soundWaits))
        bookmarks.choose(theme)
        XCTAssertNil(session.player.segment, "a touch waits for the sound")
        bookmarks.rename(theme)
        bookmarks.name("Bridge")
        await until { bookmarks.entries.first?.name == "Bridge" }
        XCTAssertEqual(bookmarks.entries.map(\.name), ["Bridge"], "a name needs no sound")
    }

    /// A mark put while a segment is being saved, both after a call still on its way: each call answers the entry it
    /// made, never the other's, so the segment kept is the one held.
    func testCallsThatOverlapEachAnswerTheEntryTheyMade() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let keeper = session.settings
        keeper.set(.speed(80))
        // The mark's call first, then the save's, both before either answers: on the old keeper the save took the
        // mark's entry in this order (async lets reach the main actor in no fixed order).
        let marked = Task { await keeper.add(start: 500, end: nil, name: nil) }
        let saved = Task { await keeper.add(start: 1_000, end: 3_000, name: "Theme") }
        let made = [await marked.value, await saved.value]
        let mark = try XCTUnwrap(made[0])
        let theme = try XCTUnwrap(made[1])
        XCTAssertEqual([mark.startMs, mark.endMs], [500, nil])
        XCTAssertEqual([theme.startMs, theme.endMs], [1_000, 3_000])
        XCTAssertEqual(theme.name, "Theme")
        XCTAssertEqual(session.bookmarks.entries, [mark, theme])
    }

    /// E-save-7: the app may be closed with no word to the screen, so where the musician stopped is kept soon after the
    /// cursor was put elsewhere, now and then while the recording sounds and at once as it is paused.
    func testWhereTheMusicianStoppedIsKeptWithoutLeavingTheRecording() async throws {
        let session = try await ready(seconds: 12)
        defer { session.disappeared() }
        session.place(at: 1_000)
        await until { session.left.kept == 1_000 }
        XCTAssertEqual(session.left.kept, 1_000, "soon after the cursor was put there")
        session.play()
        try await Task.sleep(for: ResumePlace.whileSounding)
        await until { (session.left.kept ?? 0) > 4_000 }
        XCTAssertEqual(session.player.state, .playing)
        let sounding = try XCTUnwrap(session.left.kept)
        XCTAssertGreaterThan(sounding, 4_000, "however long it sounds, not far behind it")
        await until { session.player.heard > sounding + 500 }
        session.play()
        await until { (session.left.kept ?? 0) > sounding }
        XCTAssertEqual(session.left.kept, session.player.heard, "where it was paused")
    }

    /// E-save-7: changes of the sound still on their way to music-core as another piece takes the screen are in the file:
    /// the second waits for the first, and nobody but the closing asks for it.
    func testChangesOfTheSoundOnTheirWayAreKeptAsAnotherPieceTakesTheScreen() async throws {
        let opened = try await piece()
        let session = try await ready(opened)
        session.settings.set(.speed(70))
        session.settings.set(.semitones(3))
        await ClosedPieces.close(opened.id)
        session.disappeared()
        let again = try await ready(reopened(try XCTUnwrap(opened.file)))
        defer { again.disappeared() }
        XCTAssertEqual([again.player.tempo.percent, again.player.shaping.semitones], [70, 3])
    }

    /// E-library-7: a piece that is only its recording, listened to and left with nothing changed, says in its file when
    /// it was opened, as every piece does.
    func testARecordingLeftUnchangedKeepsInItsFileWhenItWasOpened() async throws {
        let piece = try await piece()
        let file = try XCTUnwrap(piece.file)
        let longAgo = Date(timeIntervalSince1970: 1_700_000_000)
        try await ProjectFiles.save(piece: piece.id, to: file, now: longAgo)
        let session = try await ready(piece)
        session.disappeared()
        var opened = longAgo
        for _ in 0..<100 where opened == longAgo {
            try await Task.sleep(for: .milliseconds(50))
            let read = await PieceSummary.read(try Data(contentsOf: file))
            opened = try XCTUnwrap(read?.opened)
        }
        XCTAssertGreaterThan(opened, longAgo)
    }

    /// E-recsaved-13: the names over a row stand on one line, each at its start and no longer than up to the next, a touch target wide at
    /// least, and whole in the row at its end.
    func testTheNamesOverARowKeepOffEachOther() {
        XCTAssertEqual(PolkaRecordingBrackets.places([100, 300], width: 1_000), [100..<300, 300..<1_000])
        XCTAssertEqual(PolkaRecordingBrackets.places([100, 110, 120], width: 1_000), [100..<144, 144..<188, 188..<1_000], "each a touch target past the one before")
        XCTAssertEqual(PolkaRecordingBrackets.places([990], width: 1_000), [956..<1_000])
        XCTAssertEqual(PolkaRecordingBrackets.places([], width: 1_000), [])
    }
}
