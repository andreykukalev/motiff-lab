import XCTest
@testable import MotiffLab

/// The saved segments and marks of a recording (2.0 stage 2; brief 4.13.10; canvas B-148; Andrei's answer 1 of 16
/// December; decision record 0042) as the recording's session keeps them through music-core: a segment saved with a
/// name given at once or later and there on the next opening; a mark put where the sound is without stopping it, its
/// name offered; a touch of a segment that loops and plays it and of a mark that moves the sound; a removal with its
/// way back; a piece opened read-only that keeps nothing new; a recording whose sound is not on this iPad, which still
/// lists what the piece keeps; and a segment drawn by a held finger with the rules of «Отсюда» and «Досюда».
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
        XCTAssertEqual(session.cannotSave, text["polkaRecording.repeat.needsSegment"])
        session.askToSave()
        XCTAssertNil(session.naming, "no segment: nothing to name")
        session.player.hold(segment: RecordingSegment(start: 1_000, end: nil))
        XCTAssertEqual(session.cannotSave, text["polkaRecording.repeat.needsSegment"], "its end is still open")

        session.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        XCTAssertNil(session.cannotSave)
        XCTAssertNil(session.current)
        session.askToSave()
        XCTAssertEqual(session.naming, .saving(1_000..<3_000))
        await session.keep(.saving(1_000..<3_000), as: "Theme")
        let theme = try XCTUnwrap(session.entries.first)
        XCTAssertEqual(session.entries.count, 1)
        XCTAssertEqual([theme.startMs, theme.endMs], [1_000, 3_000])
        XCTAssertEqual(theme.name, "Theme")
        XCTAssertEqual(session.current?.id, theme.id, "the segment in the loop is the saved one")
        XCTAssertEqual(session.cannotSave, text["polkaRecording.saved.isSaved"])
        XCTAssertEqual(session.placeWords?.name, "Theme")
        XCTAssertEqual(session.placeWords?.named, true)
        XCTAssertEqual(session.placeWords?.detail, text.format("polkaRecording.span", "0:01", "0:03"))
        XCTAssertEqual(session.notice?.text, text.format("polkaRecording.saved.told.saved", session.described(theme)))
        XCTAssertEqual(session.touchWords(of: theme),
                       text.format("polkaRecording.saved.open", text.format("polkaRecording.saved.described", text.format("polkaRecording.saved.quoted", "Theme"), "0:01–0:03")))

        await session.keep(.entry(theme), as: nil)
        let unnamed = try XCTUnwrap(session.entries.first)
        XCTAssertNil(unnamed.name, "an emptied name is taken off")
        XCTAssertEqual(unnamed.id, theme.id)
        XCTAssertEqual(session.title(of: unnamed), text["polkaRecording.saved.segment"])
        XCTAssertEqual(session.touchWords(of: unnamed), text.format("polkaRecording.saved.open", "0:01–0:03"))
        XCTAssertEqual(session.placeWords?.named, false)
        await session.keep(.entry(unnamed), as: "Bridge")
        session.disappeared()

        let again = try await ready(reopened(try XCTUnwrap(opened.file)))
        defer { again.disappeared() }
        XCTAssertEqual(again.entries.map(\.name), ["Bridge"], "the piece's file kept it as it was saved")
        XCTAssertEqual(again.entries.first?.id, theme.id)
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
        XCTAssertEqual(session.notice?.text, text.format("polkaRecording.saved.told.marked", SourceLayers.duration(mark.startMs)))
        XCTAssertEqual(session.title(of: mark), text["polkaRecording.mark"])
        XCTAssertEqual(session.touchWords(of: mark), text.format("polkaRecording.saved.goto", SourceLayers.duration(mark.startMs)))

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

    /// Kit rules, «Уведомление»: a removal asks nothing and is told with «Вернуть прежнее», which puts the entry
    /// back as it was, under its id.
    func testARemovedEntryComesBackFromItsNoticeAsItWas() async throws {
        let (session, theme) = try await withTheme()
        defer { session.disappeared() }
        let text = session.text
        await session.drop(theme)
        XCTAssertEqual(session.entries, [])
        XCTAssertEqual(session.notice?.text, text.format("polkaRecording.saved.told.removed.segment", session.described(theme)))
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
        XCTAssertEqual(session.notice?.text, text.format("polkaRecording.saved.told.removed.mark", "0:02"))
        XCTAssertEqual(session.entries, [theme])
    }

    /// A piece a later version saved is opened to read (0026): its segments and marks are there to listen to, nothing
    /// new is kept and that is said, and its file is not written.
    func testAPieceOpenedReadOnlyShowsItsEntriesAndKeepsNothingNew() async throws {
        let opened = try await piece()
        let (first, theme) = try await withTheme(opened)
        first.disappeared()
        let file = try XCTUnwrap(opened.file)
        var again = try await reopened(file)
        again.file = file
        again.own?.readOnly = true
        let before = try Data(contentsOf: file)
        let session = try await ready(again)
        defer { session.disappeared() }
        let text = session.text
        XCTAssertEqual(session.entries, [theme])
        XCTAssertEqual(session.keepsNothing, text["polkaRecording.saved.readOnly"])
        session.open(theme)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000), "it loops as in any piece")
        session.play()

        session.player.hold(segment: RecordingSegment(start: 100, end: 600))
        XCTAssertEqual(session.cannotSave, text["polkaRecording.saved.readOnly"])
        session.askToSave()
        XCTAssertNil(session.naming)
        session.addMark()
        await session.mark(at: 300)
        XCTAssertEqual(session.notice?.text, text["polkaRecording.saved.readOnly"], "said, not dropped in silence")
        await session.drop(theme)
        await session.keep(.entry(theme), as: "Other")
        XCTAssertEqual(session.entries, [theme])
        await session.settings.save()
        XCTAssertEqual(try Data(contentsOf: file), before)
    }

    /// Brief 4.13.10: a segment drawn by a finger held on the wave and moved, in either direction, with the rules of
    /// the edges set by «Отсюда» and «Досюда»: the least length, the recording's ends. A hold alone changes nothing;
    /// a gesture the system took away leaves the segment as it was; the playing sound waits and then goes round.
    func testASegmentIsDrawnByAHeldFingerWithTheRulesOfTheEdges() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        // «Повтор» off: it turns off only while a segment stands, and stays off once the segment is taken off.
        session.player.hold(segment: RecordingSegment(start: 3_000, end: 3_500))
        session.toggleRepeat()
        session.player.hold(segment: nil)
        XCTAssertFalse(session.player.cycle)
        session.beginDraw(at: 1_000)
        session.draw(to: 1_000)
        XCTAssertNil(session.player.segment, "a hold alone draws nothing")
        session.endDraw()
        XCTAssertNil(session.drawing)
        XCTAssertFalse(session.player.cycle)

        session.beginDraw(at: 1_000)
        session.draw(to: 1_040)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 1_000 + RecordingSegment.least), "never shorter than the least")
        session.draw(to: 9_000)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 4_000), "no further than the recording")
        session.moveEdge(.start, to: 0)
        XCTAssertEqual(session.player.segment?.start, 1_000, "a handle does not move under the drawing finger")
        session.draw(to: 200)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 200, end: 1_000), "drawn to the left")
        session.endDraw()
        XCTAssertTrue(session.player.cycle, "«Повтор» comes on, as with «Досюда»")
        XCTAssertNil(session.notice, "nothing was replaced")

        let drawn = RecordingSegment(start: 200, end: 1_000)
        session.beginDraw(at: 2_000)
        session.draw(to: 2_500)
        session.endDraw(cancelled: true)
        XCTAssertEqual(session.player.segment, drawn, "a gesture taken away changes nothing")

        session.play()
        XCTAssertEqual(session.player.state, .playing)
        session.beginDraw(at: 2_000)
        XCTAssertEqual(session.player.state, .playing, "the hold alone does not stop the sound")
        session.draw(to: 3_000)
        XCTAssertEqual(session.player.state, .stopped, "the sound waits while the finger draws")
        session.endDraw()
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 2_000, end: 3_000))
        XCTAssertEqual(session.player.state, .playing, "and goes round the new segment")
        XCTAssertTrue((2_000..<3_000).contains(session.player.heard), "\(session.player.heard)")
        XCTAssertEqual(session.notice?.bringsBack, true, "the whole segment it replaced has its way back")
        session.play()
        session.bringBack()
        XCTAssertEqual(session.player.segment, drawn)
    }

    /// E-recsaved-9: a gesture that went without telling its end (iPadOS 17 tells none of a gesture taken away) leaves
    /// no drawing open: the next hold takes it back first, as cancelled, so the segment before is the segment, the
    /// sound that waited plays on, and the handles move again once the new drawing ends.
    func testADrawingWhoseGestureNeverToldItsEndIsTakenBackByTheNextHold() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let own = RecordingSegment(start: 200, end: 900)
        session.player.hold(segment: own)
        session.play()
        session.beginDraw(at: 2_000)
        session.draw(to: 3_000)
        XCTAssertEqual(session.player.state, .stopped)

        session.beginDraw(at: 1_500)
        XCTAssertEqual(session.player.segment, own, "the drawing left open is taken back")
        XCTAssertEqual(session.player.state, .playing, "and the sound it made wait plays on")
        XCTAssertEqual(session.drawing, PolkaRecordingSession.Drawing(anchor: 1_500, before: own), "the new hold begins its own")
        session.draw(to: 1_900)
        session.endDraw()
        session.play()
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_500, end: 1_900))
        XCTAssertNil(session.drawing)
        session.moveEdge(.start, to: 1_400)
        XCTAssertEqual(session.player.segment?.start, 1_400, "a handle moves again")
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

    /// A flag stands in the room between two rows of the wave and no higher: it never lies over the times written
    /// under the row before.
    func testAFlagFitsBetweenTwoRowsOfTheWave() {
        XCTAssertLessThanOrEqual(PolkaRecordingFlags.rise, PolkaMeasure.waveRowGap)
        XCTAssertGreaterThanOrEqual(PolkaRecordingFlags.rise, PolkaSize.touchMin, "and is no less than a touch zone")
    }
}
