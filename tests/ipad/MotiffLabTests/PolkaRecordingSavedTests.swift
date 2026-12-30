import XCTest
@testable import MotiffLab

/// The saved segments and marks of a recording (2.0 stage 2; brief 4.13.10; canvas B-148; Andrei's answer 1 of 16
/// December; decision record 0042) as the recording's session keeps them through music-core: a segment saved with a
/// name given at once or later and there on the next opening; a mark put where the sound is without stopping it, its
/// name offered; a touch of a segment that loops and plays it and of a mark that moves the sound; a removal with its
/// way back; a piece opened read-only that keeps nothing new; and a recording whose sound is not on this iPad, which
/// still lists what the piece keeps.
@MainActor
final class PolkaRecordingSavedTests: RecordingSessionTestCase {
    private typealias Entry = RecordingWorkAnswer.Segment

    /// A session with the segment 0:01–0:03 saved as «Theme».
    private func withTheme(_ piece: OpenPiece? = nil) async throws -> (session: PolkaRecordingSession, theme: Entry) {
        let session: PolkaRecordingSession
        if let piece { session = try await ready(piece) } else { session = try await ready() }
        session.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        await session.keep(.saving(1_000..<3_000), as: "Theme")
        return (session, try XCTUnwrap(session.entries.first))
    }

    /// B-148, «Сохранить выделенное как отрезок»: it waits for a segment with both ends, asks the name at once, and
    /// the segment saved is the one open in the list and named on the shelf; the name can be changed and taken off
    /// later; the piece's file has the segment for the next opening without anything else being done.
    func testASegmentIsSavedWithANameGivenAtOnceOrLaterAndIsThereOnTheNextOpening() async throws {
        let opened = try await piece()
        let session = try await ready(opened)
        let text = session.text
        XCTAssertEqual(session.entries, [])
        XCTAssertNil(session.keepsNothing)
        XCTAssertEqual(session.cannotSave, text["polkaRecording.segment.unset"])
        session.askToSave()
        XCTAssertNil(session.naming, "no segment: nothing to name")
        session.player.hold(segment: RecordingSegment(start: 1_000, end: nil))
        XCTAssertEqual(session.cannotSave, text["polkaRecording.segment.endUnset"], "its end is still open")

        session.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        XCTAssertNil(session.cannotSave)
        XCTAssertNil(session.current)
        session.askToSave()
        XCTAssertEqual(session.naming, .saving(1_000..<3_000))
        await session.keep(.saving(1_000..<3_000), as: "Theme")
        let theme = try XCTUnwrap(session.entries.first)
        XCTAssertEqual(session.entries.count, 1)
        XCTAssertEqual([theme.startMs, theme.endMs], [1_000, 3_000])
        XCTAssertEqual(session.length(of: theme), text.format("polkaRecording.saved.length", "2", "0"), "«2,0 с», R-01's way")
        let span = text.format("polkaRecording.span", "0:01,0", "0:03,0")
        XCTAssertEqual(session.time(of: theme), span, "its ends to the tenth, as its length, so they add up (R-01)")
        XCTAssertEqual(theme.name, "Theme")
        XCTAssertEqual(session.current?.id, theme.id, "the segment in the loop is the saved one")
        XCTAssertEqual(session.cannotSave, text["polkaRecording.saved.isSaved"])
        XCTAssertEqual(session.placeWords?.name, "Theme")
        XCTAssertEqual(session.placeWords?.named, true)
        XCTAssertEqual(session.placeWords?.detail, span, "the shelf writes its ends as the list does (Andrei's answer 2 of 18.12)")
        XCTAssertEqual(session.notice?.text, text["polkaRecording.saved.told.saved"])
        XCTAssertEqual(session.notice?.detail, session.described(theme))
        XCTAssertEqual(session.touchWords(of: theme),
                       text.format("polkaRecording.saved.open", text.format("polkaRecording.saved.described", text.format("polkaRecording.saved.quoted", "Theme"), span)))

        await session.keep(.entry(theme), as: nil)
        let unnamed = try XCTUnwrap(session.entries.first)
        XCTAssertNil(unnamed.name, "an emptied name is taken off")
        XCTAssertEqual(unnamed.id, theme.id)
        XCTAssertEqual(session.title(of: unnamed), text["polkaRecording.saved.segment"])
        XCTAssertEqual(session.touchWords(of: unnamed), text.format("polkaRecording.saved.open", span))
        XCTAssertEqual(session.placeWords?.named, false)
        await session.keep(.entry(unnamed), as: "Bridge")
        session.disappeared()

        let again = try await ready(reopened(try XCTUnwrap(opened.file)))
        defer { again.disappeared() }
        XCTAssertEqual(again.entries.map(\.name), ["Bridge"], "the piece's file kept it as it was saved")
        XCTAssertEqual(again.entries.first?.id, theme.id)
    }

    /// The list goes by the recording, not by when a segment was saved (#1388).
    func testASegmentSavedLaterButSoundingEarlierStandsHigher() async throws {
        let (session, theme) = try await withTheme()
        defer { session.disappeared() }
        await session.keep(.saving(0..<900), as: "Upbeat")
        await session.mark(at: 1_500)
        await session.keep(.saving(2_000..<3_500), as: "Answer")
        XCTAssertEqual(session.entries.map(\.name), ["Upbeat", "Theme", nil, "Answer"])
        XCTAssertEqual(session.entries[1].id, theme.id)
    }

    /// Andrei's answer 1: «Метка» puts a mark where the sound is now, at once and without stopping the sound; the
    /// notice offers its name, which is never asked first; a press that follows at once is dropped.
    func testAMarkIsPutWhereTheSoundIsWithoutStoppingItAndItsNameIsOffered() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let text = session.text
        session.place(at: 500)
        session.play()
        XCTAssertEqual(session.player.state, .playing)
        session.addMark()
        session.addMark()
        await until { session.entries.count == 1 && session.notice != nil }
        XCTAssertEqual(session.player.state, .playing, "the sound goes on")
        session.play()
        await session.settings.kept()
        let mark = try XCTUnwrap(session.entries.first)
        XCTAssertEqual(session.entries.count, 1, "the second press followed at once")
        XCTAssertTrue(mark.isMark)
        XCTAssertNil(mark.name)
        XCTAssertTrue((500...2_000).contains(mark.startMs), "\(mark.startMs)")
        let at = text.format("polkaRecording.exact", SourceLayers.duration(mark.startMs), String(mark.startMs % 1_000 / 100))
        XCTAssertEqual(session.notice?.text, text.format("polkaRecording.saved.told.marked", at), "to the tenth, «0:01,2»")
        XCTAssertEqual(session.title(of: mark), text["polkaRecording.mark"])
        XCTAssertEqual(session.touchWords(of: mark), text.format("polkaRecording.saved.goto", at))

        let offer = try XCTUnwrap(session.offer)
        XCTAssertEqual(offer.title, text["polkaRecording.saved.name.mark"])
        XCTAssertNil(session.naming, "the name is offered, not asked")
        offer.perform()
        XCTAssertEqual(session.naming, .entry(mark))
        await session.keep(.entry(mark), as: "Here")
        XCTAssertEqual(session.entries.first?.name, "Here")
        XCTAssertEqual(session.entries.first?.startMs, mark.startMs, "a name moves nothing")

        XCTAssertNil(session.offer, "a mark with a name is offered none")
    }

    /// B-148: a touch of a saved segment makes it the loop and plays it from its start; a touch of a mark puts the
    /// sound at its point. A whole segment that was not saved and is replaced has its way back; a saved one has the
    /// list.
    func testATouchOfASavedSegmentLoopsAndPlaysItAndOfAMarkMovesTheSound() async throws {
        let (session, theme) = try await withTheme()
        defer { session.disappeared() }
        await session.mark(at: 3_500)
        let mark = try XCTUnwrap(session.entries.last)
        XCTAssertEqual(session.entries.map(\.id), [theme.id, mark.id], "in the order of the recording")
        // «Повтор» turns off only while a segment stands; taken off, the segment leaves it off.
        session.toggleRepeat()
        XCTAssertFalse(session.player.cycle)
        session.clearSegment()
        XCTAssertNotEqual(session.notice?.bringsBack, true, "a saved segment taken off needs no way back")
        XCTAssertFalse(session.player.cycle)

        session.open(theme)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000))
        XCTAssertTrue(session.player.cycle, "«Повтор» comes on")
        XCTAssertEqual(session.player.state, .playing)
        XCTAssertTrue((1_000..<3_000).contains(session.player.heard), "\(session.player.heard)")
        XCTAssertEqual(session.current?.id, theme.id)
        session.play()
        XCTAssertEqual(session.player.state, .stopped)

        session.open(mark)
        XCTAssertEqual(session.player.heard, 3_500)
        XCTAssertEqual(session.player.state, .stopped, "a mark moves the sound and starts nothing")
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000), "and leaves the segment")

        let own = RecordingSegment(start: 200, end: 900)
        session.player.hold(segment: own)
        session.open(theme)
        XCTAssertEqual(session.notice?.bringsBack, true, "the segment that was not saved has its way back")
        session.play()
        session.bringBack()
        XCTAssertEqual(session.player.segment, own)
    }

    /// The shelf's arrows (Andrei's answer 4 of 21.12): to the saved segment after or before the one in the loop, or
    /// the cursor with none, opened as a touch of it in «Отрезки» opens it; a bookmark is no segment; with nothing on
    /// that side, or nothing saved, the notice says so and the segment stays.
    func testTheShelfsArrowsOpenTheNeighbouringSavedSegment() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let text = session.text
        session.nextSegment()
        XCTAssertEqual(session.notice?.text, text["polkaRecording.segment.none"])
        XCTAssertNil(session.player.segment)

        session.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        await session.keep(.saving(1_000..<3_000), as: "Theme")
        await session.mark(at: 3_500)
        XCTAssertEqual(session.savedSegments.map(\.name), ["Theme"], "the bookmark is not one of them")
        session.clearSegment()
        session.place(at: 0)

        session.nextSegment()
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000))
        XCTAssertEqual(session.current?.name, "Theme")
        XCTAssertTrue(session.player.cycle, "opened as its row opens it: «Повтор» on, playing")
        XCTAssertEqual(session.player.state, .playing)
        session.play()
        session.nextSegment()
        XCTAssertEqual(session.notice?.text, text["polkaRecording.segment.last"])
        session.previousSegment()
        XCTAssertEqual(session.notice?.text, text["polkaRecording.segment.first"])
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000), "the segment stays")

        session.clearSegment()
        session.place(at: 3_800)
        session.previousSegment()
        XCTAssertEqual(session.current?.name, "Theme", "with no segment, from where the sound is")
        session.play()
    }

    /// Kit rules, «Сообщение»: a removal asks nothing and is told with «Вернуть прежнее», which puts the entry
    /// back as it was, under its id.
    func testARemovedEntryComesBackFromItsNoticeAsItWas() async throws {
        let (session, theme) = try await withTheme()
        defer { session.disappeared() }
        let text = session.text
        await session.drop(theme)
        XCTAssertEqual(session.entries, [])
        XCTAssertEqual(session.notice?.text, text["polkaRecording.saved.told.removed.segment"])
        XCTAssertEqual(session.notice?.detail, session.described(theme))
        XCTAssertEqual(session.notice?.bringsBack, true)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000), "the loop stays")
        XCTAssertNil(session.cannotSave, "and can be saved again")

        session.bringBack()
        await until { session.entries.count == 1 }
        XCTAssertEqual(session.entries, [theme])
        XCTAssertNil(session.notice)

        await session.mark(at: 2_000)
        let mark = try XCTUnwrap(session.entries.first { $0.isMark })
        await session.drop(mark)
        XCTAssertEqual(session.notice?.text, text["polkaRecording.saved.told.removed.mark"])
        XCTAssertEqual(session.notice?.detail, "0:02,0")
        XCTAssertEqual(session.entries, [theme])
    }

    /// A piece a later version saved is opened to read (0026): its segments and marks are there to listen to; one tried is
    /// refused by music-core and told to the piece's screen, whose window says why, with no notice beside it and no name asked
    /// in vain (NE-34), and its file is not written.
    func testAPieceOpenedReadOnlyShowsItsEntriesAndKeepsNothingNew() async throws {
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
        let tries = ReadOnlyTries(of: again.id)
        XCTAssertEqual(session.entries, [theme])
        session.open(theme)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000), "it loops as in any piece")
        session.play()
        XCTAssertEqual(tries.count, 0, "listened to")

        session.player.hold(segment: RecordingSegment(start: 100, end: 600))
        XCTAssertNil(session.cannotSave, "it can be pressed, and says why")
        session.askToSave()
        session.ask(.entry(theme))
        XCTAssertNil(session.naming)
        XCTAssertEqual(tries.count, 2)
        await session.mark(at: 300)
        await session.drop(theme)
        await session.keep(.entry(theme), as: "Other")
        await tries.reach(5)
        XCTAssertNil(session.notice, "the window alone")
        XCTAssertEqual(session.entries, [theme])
        await session.settings.save()
        XCTAssertEqual(try Data(contentsOf: file), before)
    }

    /// E-recsaved-15: a recording whose sound is not on this iPad (the piece came by sync, which carries no sound) still
    /// lists the segments and marks the piece keeps, and they can be named and removed; what needs the sound waits
    /// and says for what.
    func testARecordingWhoseSoundIsNotOnThisIPadStillListsWhatThePieceKeeps() async throws {
        let opened = try await piece()
        let (first, theme) = try await withTheme(opened)
        first.disappeared()
        let file = try XCTUnwrap(opened.file)
        try FileManager.default.removeItem(at: OriginalSounds.folder(project: try XCTUnwrap(opened.own?.id)))
        var again = try await reopened(file)
        again.file = file
        let session = PolkaRecordingSession(piece: again)
        await session.appeared()
        defer { session.disappeared() }
        XCTAssertEqual(session.sound, .missing)
        XCTAssertEqual(session.entries, [theme], "what the piece keeps is read without the sound")
        XCTAssertNil(session.keepsNothing, "nothing failed to be read")
        let waits = try XCTUnwrap(session.soundWaits)
        XCTAssertEqual(session.cannotSave, waits)
        session.open(theme)
        XCTAssertNil(session.player.segment, "a touch waits for the sound")
        await session.keep(.entry(theme), as: "Bridge")
        XCTAssertEqual(session.entries.map(\.name), ["Bridge"], "a name needs no sound")
    }

    /// A mark put while a segment is being saved, both after a call still on its way: each call answers the entry it
    /// made, never the other's, so the segment saved is the one held in the loop and the mark's notice is the mark's.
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
        XCTAssertEqual(session.entries, [mark, theme])
    }

    /// E-save-7: the app may be closed with no word to the screen, so where the musician stopped is kept soon after the
    /// cursor was put elsewhere, now and then while the recording sounds and at once as it is paused.
    func testWhereTheMusicianStoppedIsKeptWithoutLeavingTheRecording() async throws {
        let suite = "PolkaRecordingSavedTests.kept"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let session = try await ready(piece(seconds: 12), defaults: defaults)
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
        XCTAssertEqual([again.player.tempo.percent, again.player.semitones], [70, 3])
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

    /// E-recsaved-13 (the stage 2 screens check, B1): names that would meet stand in lanes, a later one a lane higher,
    /// and the lowest lane stands over the cursor's knob; a lane is a touch zone tall.
    func testFlagsThatWouldMeetStandInLanesOverTheCursorsKnob() {
        let gap = Double(PolkaSpace.xs)
        XCTAssertEqual(PolkaRecordingFlagLanes.lanes(of: [0...100, 50...120], gap: gap), [0, 1], "«тема первая» and «вход» apart")
        XCTAssertEqual(PolkaRecordingFlagLanes.lanes(of: [0...100, 102...150], gap: gap), [0, 1], "nearer than the gap")
        XCTAssertEqual(PolkaRecordingFlagLanes.lanes(of: [0...100, 104...150, 60...90], gap: gap), [0, 0, 1])
        XCTAssertEqual(PolkaRecordingFlagLanes.lanes(of: [0...100, 50...120, 90...200], gap: gap), [0, 1, 2])
        XCTAssertEqual(PolkaRecordingFlagLanes.lanes(of: [0...100, 50...120, 200...300, 210...260], gap: gap), [0, 1, 0, 1],
                       "a name clear of those before goes back to the lowest lane")
        XCTAssertEqual(PolkaRecordingFlagLanes.lanes(of: [300...400, 100...200], gap: gap), [0, 0], "a name to the left of its line")
        XCTAssertGreaterThan(PolkaRecordingFlags.clearance, PolkaSpace.lg + PolkaMeasure.playheadKnob / 2, "clear of the knob's top")
        XCTAssertGreaterThanOrEqual(PolkaRecordingFlags.rise, PolkaSize.touchMin, "a lane is no less than a touch zone")
    }
}
