import AVFoundation
import Combine
import XCTest
@testable import MotiffLab

/// The recording's screen (2.0 stage 2; brief 4.13.10; canvas B-145 to B-147, B-118) as its session holds it, on a
/// piece made from a tone as «Добавить пьесу» makes one: the sound and the wave as it opens, the words of the place
/// block and of the line under the wave through «Отсюда» and «Досюда», what is said when the sound is not on this
/// iPad, when the recording ends and when the iPad's audio is taken, which pieces the library opens; the wave drawn
/// close and the segment's edges moved by tenths of a second (B-146); and the sound's settings heard at once, kept by
/// music-core and there on the next opening, but never written for a piece opened read-only (B-147).
@MainActor
final class PolkaRecordingSessionTests: RecordingSessionTestCase {
    func testARecordingOpensWithItsSoundReadyItsWaveAndHowToListen() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        XCTAssertEqual(session.player.length, 4_000)
        XCTAssertNotNil(session.wave, "the levels are read")
        XCTAssertEqual(session.wave?.window, RecordingWave.fine)
        XCTAssertNil(session.soundWaits)
        XCTAssertNil(session.placeWords, "no segment yet")
        XCTAssertFalse(session.segmentOpen)
        XCTAssertEqual(session.hint, session.text["polkaRecording.hint"])
    }

    /// Andrei's answer 4 of 18.12 (E-recscreen-33, E-polka-library-1): the recording opens where the musician stopped,
    /// paused, as the notes open at their resume point, and the library's card says it, «0:01 записи»; heard to its
    /// end, or kept past the end of the sound this iPad has, it opens at 0:00; a sound not on this iPad keeps nothing.
    func testARecordingReopensPausedWhereTheMusicianStoppedAndItsCardSaysIt() async throws {
        let suite = "PolkaRecordingSessionTests.place"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let opened = try await piece()
        let file = try XCTUnwrap(opened.file)
        let project = try XCTUnwrap(opened.own?.id)
        let original = try XCTUnwrap(opened.recording)
        let russian = UIText.of("ru")
        func card() -> PolkaLibraryFactsWords.Place {
            PolkaLibraryFactsWords.place(nil, entry: LibraryEntry.of(ProjectFiles.Entry(url: file, modified: Date()), opened.own),
                                         text: russian, defaults: defaults)
        }
        let first = try await ready(opened, defaults: defaults)
        XCTAssertNil(first.left.kept)
        XCTAssertEqual(card(), .notOpened, "«ещё не открывали»")
        first.place(at: 1_200)
        first.disappeared()
        XCTAssertEqual(ViewStates.recordingPlace(project, original, in: defaults), 1_200)
        XCTAssertEqual(card(), .at("0:01 записи"))

        let again = try await ready(reopened(file), defaults: defaults)
        XCTAssertEqual(again.player.heard, 1_200, "back where the musician stopped")
        XCTAssertEqual(again.player.state, .stopped, "paused: nothing starts by itself")
        again.place(at: 4_000)
        again.disappeared()
        XCTAssertEqual(ViewStates.recordingPlace(project, original, in: defaults), 0, "heard to its end: its start, where it opens")

        ViewStates.keepRecordingPlace(9_000, project, original, in: defaults)
        let past = try await ready(reopened(file), defaults: defaults)
        XCTAssertEqual(past.player.heard, 0, "a place past the end of the sound here: 0:00")
        past.disappeared()

        ViewStates.keepRecordingPlace(1_500, project, original, in: defaults)
        try FileManager.default.removeItem(at: OriginalSounds.folder(project: project))
        let away = PolkaRecordingSession(piece: try await reopened(file), defaults: defaults)
        await away.appeared()
        XCTAssertEqual(away.sound, .missing)
        away.disappeared()
        XCTAssertEqual(ViewStates.recordingPlace(project, original, in: defaults), 1_500, "a sound not here was not listened to")
        XCTAssertNil(ViewStates.recordingPlace(project, "src_other", in: defaults), "each recording of a piece its own")
    }

    /// E-save-7: the app may be closed with no word to the screen, so where the musician stopped is kept soon after the
    /// cursor was put elsewhere, now and then while the recording sounds and at once as it is paused.
    func testWhereTheMusicianStoppedIsKeptWithoutLeavingTheRecording() async throws {
        let suite = "PolkaRecordingSessionTests.kept"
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

    /// The stage 2 screens check, S10: «Повтор и скорость работают и без нот» only where the piece has no notes; a
    /// recording of a piece with notes says only how to listen (brief 4.13.9).
    func testOnlyARecordingAloneSaysItWorksWithoutNotes() async throws {
        let alone = try await piece()
        var withNotes = alone
        withNotes.recording = nil
        let session = try await ready(withNotes, original: alone.recording)
        defer { session.disappeared() }
        XCTAssertEqual(session.hint, session.text["polkaRecording.hint.withNotes"])
        XCTAssertNotEqual(session.text["polkaRecording.hint.withNotes"], session.text["polkaRecording.hint"])
    }

    /// A piece that came from online has no sound here (0030): the screen says so and what to do, and nothing plays.
    func testAPieceWhoseSoundIsNotOnThisIPadSaysSoAndNothingPlays() async {
        let session = PolkaRecordingSession(piece: OpenPiece(id: 9_000_145, title: "Away", pages: [], timemap: "", recording: "src_gone"))
        await session.appeared()
        defer { session.disappeared() }
        XCTAssertEqual(session.sound, .missing)
        XCTAssertEqual(session.hint, session.text["polkaRecording.missing"])
        XCTAssertEqual(session.soundWaits, session.text["polkaRecording.missing.short"])
        session.play()
        session.markEdge(.start)
        XCTAssertEqual(session.player.state, .stopped)
        XCTAssertNil(session.player.segment)
        XCTAssertNil(session.notice, "a press that cannot act says nothing more")
    }

    /// B-145, R-06: «Отсюда» puts the start where the cursor is and the segment grows behind the cursor, the block saying
    /// its length and ends as far as it has grown, «1,5 с», «0:01,0–0:02,5» (B5 of the 1.22 screen check: «конец ещё не
    /// задан» did not fit the block), VoiceOver that its end is not set; «Досюда» closes it, «2,0 с», «0:01,0–0:03,0»
    /// (R-01, the ends to the tenth: Andrei's answer 2 of 18.12), and «Повтор» is on; a press of the same edge that
    /// follows at once is dropped, and after the gap «Досюда» sets the end again.
    func testFromHereAndToHereMakeTheSegmentTheBlockAndTheHintSay() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let text = session.text
        session.place(at: 1_000)
        let moved = session.moves
        XCTAssertGreaterThan(moved, 0, "what shows the sound's place is drawn anew")

        session.markEdge(.start)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: nil))
        XCTAssertTrue(session.segmentOpen)
        XCTAssertEqual(session.placeWords?.name, text.format("polkaRecording.saved.length", "0", "0"), "not grown yet")
        XCTAssertEqual(session.placeWords?.detail, text.format("polkaRecording.span", session.exact(1_000), session.exact(1_000)))
        XCTAssertEqual(session.placeWords(at: 2_500)?.name, text.format("polkaRecording.saved.length", "1", "5"), "grown to the cursor (R-06)")
        XCTAssertEqual(session.placeWords(at: 2_500)?.detail, text.format("polkaRecording.span", session.exact(1_000), session.exact(2_500)))
        XCTAssertEqual(session.placeWords(at: 2_500)?.spoken, text.format("polkaRecording.open.spoken", session.exact(1_000)))
        XCTAssertEqual(session.hint, text.format("polkaRecording.hint.open", session.exact(1_000)))
        XCTAssertEqual(session.edgeHint(.end, at: 2_500), text.format("polkaRecording.untilHere.hint", "0:02,5"))

        session.place(at: 3_000)
        session.markEdge(.end)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000))
        session.place(at: 3_500)
        session.markEdge(.end)
        XCTAssertEqual(session.player.segment?.end, 3_000, "a press of the same edge within the gap is dropped")
        try await Task.sleep(for: .milliseconds(Int(RecordingMarkPresses.gap * 1000) + 50))
        session.place(at: 3_000)
        session.markEdge(.end)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000))
        XCTAssertFalse(session.segmentOpen)
        XCTAssertTrue(session.player.cycle, "«Повтор» comes on with the end")
        XCTAssertEqual(session.placeWords?.name, text.format("polkaRecording.saved.length", "2", "0"), "its length over its ends (R-01)")
        XCTAssertEqual(session.placeWords?.detail, text.format("polkaRecording.span", session.exact(1_000), session.exact(3_000)))
        XCTAssertNil(session.hint, "a whole segment needs no words")

        session.clearSegment()
        XCTAssertNil(session.player.segment)
        XCTAssertNil(session.placeWords)
        XCTAssertEqual(session.hint, text["polkaRecording.hint"])
    }

    /// Kit rules, «Уведомление»: a whole segment taken off, by «Снять выделение» or by «Отсюда» for the next one, is
    /// told with the way back, and «Вернуть прежний» makes it the segment again; a start alone goes with no words.
    func testAWholeSegmentTakenOffComesBackFromItsNotice() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let whole = RecordingSegment(start: 1_000, end: 3_000)
        let said = session.text.format("polkaPiece.cleared", session.text.format("polkaRecording.span", session.exact(1_000), session.exact(3_000)))
        session.player.hold(segment: whole)

        session.clearSegment()
        XCTAssertEqual(session.notice?.text, said)
        XCTAssertEqual(session.notice?.bringsBack, true)
        session.bringBack()
        XCTAssertEqual(session.player.segment, whole)
        XCTAssertNil(session.notice)

        session.place(at: 2_000)
        session.markEdge(.start)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 2_000, end: nil), "«Отсюда» starts the next segment")
        XCTAssertEqual(session.notice?.text, said)
        XCTAssertEqual(session.notice?.backTitle, session.text["polkaRecording.bringBack"], "«Вернуть прежний»")
        session.bringBack()
        XCTAssertEqual(session.player.segment, whole)

        session.player.hold(segment: RecordingSegment(start: 500, end: nil))
        session.clearSegment()
        XCTAssertNil(session.player.segment)
        XCTAssertNil(session.notice, "a start alone goes with no words")
    }

    /// Brief 6.6 and 6.5: the recording heard to its end, and the audio taken by a call, are said under the wave for as
    /// long as they are so; the musician's next press takes the words away.
    func testTheRecordingsEndAndAnInterruptionAreSaidUntilTheMusicianActs() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let text = session.text
        session.place(at: 3_700)
        session.play()
        XCTAssertEqual(session.player.state, .playing)
        await until { session.player.state == .stopped }
        XCTAssertEqual(session.hint, text.format("polkaRecording.ended", text["polkaRecording.listen"]), "Play is named in words")

        session.play()
        XCTAssertEqual(session.hint, text["polkaRecording.hint"], "Play starts over and the words go")
        await until { session.player.heard > 100 }
        NotificationCenter.default.post(name: AVAudioSession.interruptionNotification, object: nil,
                                        userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue])
        await Task.yield()
        XCTAssertEqual(session.player.state, .stopped)
        XCTAssertEqual(session.hint, text.format("polkaRecording.interrupted", SourceLayers.duration(session.player.heard), session.listenTitle))
        XCTAssertEqual(session.hint?.contains(text["polkaRecording.listen"]), true)
        session.step(later: true)
        XCTAssertEqual(session.hint, text["polkaRecording.hint"], "a move of the sound takes the words away")
    }

    /// Kit rules, 18.12: VoiceOver moves the cursor a tenth of a second, within the recording.
    func testTheSpeedStepsWithinItsRangeAndVoiceOversStepIsATenthWithinTheRecording() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        // The shelf's speed writes through the keeper (PolkaSpeedControl), heard at once and held within the range.
        session.settings.set(.speed(70))
        XCTAssertEqual(session.player.tempo.percent, 70)
        session.settings.set(.speed(TempoReading.percentRange.lowerBound - PolkaBehavior.speedStep))
        XCTAssertEqual(session.player.tempo.percent, TempoReading.percentRange.lowerBound)
        session.step(later: false)
        XCTAssertEqual(session.player.heard, 0)
        session.step(later: true)
        XCTAssertEqual(session.player.heard, 100, "a tenth of a second")
        session.place(at: 3_950)
        session.step(later: true)
        XCTAssertEqual(session.player.heard, 4_000, "a step past the end stops at it")
    }

    /// A row says the sound's place as it was last drawn: while VoiceOver runs, each look of the wave at the playing
    /// sound draws the screen anew; with no VoiceOver a look draws nothing.
    func testALookAtThePlayingSoundDrawsTheScreenAnewOnlyForVoiceOver() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        var drawn = 0
        let watching = session.objectWillChange.sink { drawn += 1 }
        defer { watching.cancel() }
        session.publishChange(forVoiceOver: false)
        XCTAssertEqual(drawn, 0)
        session.publishChange(forVoiceOver: true)
        XCTAssertEqual(drawn, 1)
    }

    /// Brief 4.16, 6.5: each trouble with the sound is said as what it is, with what to do. A file that could not be
    /// read is not the iPad's audio that did not start; and no text sends the musician to a sign VoiceOver reads as a
    /// shape, Play is named by its words.
    func testEachTroubleWithTheSoundHasItsOwnWordsAndPlayIsNamedInWords() {
        typealias Sound = PolkaRecordingSession.Sound
        for language in ["ru", "en"] {
            let text = UIText(language: language)
            XCTAssertNil(Sound.ready.words(text))
            XCTAssertEqual(Sound.failed(.noSound).words(text)?.line, text["polkaRecording.noAudio"])
            XCTAssertEqual(Sound.failed(.noSound).words(text)?.short, text["polkaRecording.noAudio.short"])
            XCTAssertEqual(Sound.failed(.unreadable).words(text)?.short, text["polkaRecording.failed.short"])
            XCTAssertNotEqual(Sound.failed(.noSound).words(text)?.line, Sound.failed(.unreadable).words(text)?.line)
            XCTAssertEqual(Sound.missing.words(text)?.line, text["polkaRecording.missing"])
            XCTAssertEqual(Sound.loading.words(text)?.short, text["polkaPiece.soundLoading.short"])
            let play = text["polkaRecording.listen"]
            for said in [text.format("polkaRecording.ended", play), text.format("polkaRecording.busy.more", play),
                         text.format("polkaRecording.interrupted", "0:12", play)] {
                XCTAssertTrue(said.contains(play), said)
                XCTAssertFalse(said.contains("▶"), said)
            }
        }
    }

    // MARK: - The wave drawn close (B-146)

    /// «Растянуть запись» shows the place of the sound close, or a whole segment at once; the place block then says the
    /// segment's ends to the tenth of a second; «Показать больше записи» and «Вся запись» bring the rows back, and so
    /// does a pinch back to the whole recording's scale.
    func testTheWaveIsDrawnCloseByStepsAndAWholeSegmentAtOnce() async throws {
        let session = try await ready(seconds: 20)
        defer { session.disappeared() }
        let text = session.text
        let scales = PolkaRecordingSession.scales
        session.rowWidth = 1130
        XCTAssertNil(session.zoom)
        XCTAssertEqual(session.zoomWords, text["polkaRecording.zoom.whole"])
        XCTAssertTrue(session.soundInView, "the rows hold the whole recording")

        session.place(at: 10_000)
        session.zoomCloser()
        XCTAssertEqual(session.zoom, RecordingWaveZoom(secondWidth: scales.whole * 2, centre: 10_000), "about the sound")
        XCTAssertEqual(session.zoomWords, text.count("polkaRecording.zoom.seconds", 20))
        XCTAssertTrue(session.canZoomCloser)
        session.zoomFarther()
        XCTAssertNil(session.zoom, "the first step back is the whole recording")

        session.player.hold(segment: RecordingSegment(start: 4_000, end: 8_000))
        let ends = text.format("polkaRecording.span", session.exact(4_000), session.exact(8_000))
        XCTAssertEqual(session.placeWords?.detail, ends, "the ends to the tenth, the wave drawn close or not (Andrei, 18.12)")
        session.zoomCloser()
        XCTAssertEqual(session.zoom?.centre, 6_000, "about the segment's middle")
        XCTAssertEqual(session.zoom.map { $0.holds(4_000, width: 1130, length: 20_000) && $0.holds(8_000, width: 1130, length: 20_000) }, true)
        XCTAssertEqual(session.placeWords?.detail, ends)
        session.showWhole()
        XCTAssertNil(session.zoom)
        XCTAssertEqual(session.placeWords?.detail, ends)

        session.pinch(from: scales.whole, by: 0.5)
        XCTAssertNil(session.zoom, "the whole recording cannot be pinched smaller")
        session.pinch(from: scales.whole, by: 2)
        XCTAssertEqual(session.zoom?.secondWidth, scales.whole * 2)
        session.pinch(from: scales.whole * 2, by: 0.1)
        XCTAssertEqual(session.zoom?.secondWidth, scales.whole, "the row stays under the fingers until they lift")
        session.endPinch()
        XCTAssertNil(session.zoom, "pinched back to the whole recording: its rows")
    }

    /// The row drawn close goes with the sound when the musician puts it elsewhere, and keeps a moved edge in view.
    func testTheRowDrawnCloseKeepsTheSoundAndAMovedEdgeInView() async throws {
        let session = try await ready(seconds: 20)
        defer { session.disappeared() }
        session.rowWidth = 565
        session.place(at: 2_000)
        session.zoomCloser()
        session.zoomCloser()
        XCTAssertEqual(session.zoom?.span(width: 565), 5_000)
        XCTAssertTrue(session.soundInView)
        session.place(at: 11_900)
        session.step(later: true)
        XCTAssertEqual(session.player.heard, 12_000)
        XCTAssertTrue(session.soundInView, "the cursor put elsewhere took the row with it")
        let moved = try XCTUnwrap(session.zoom)
        session.drag(from: moved, by: 565)
        XCTAssertFalse(session.soundInView, "dragged a row's width away")
        session.followSound()
        XCTAssertTrue(session.soundInView, "«Вернуться к игре»")
    }

    /// «Чуть раньше» and «Чуть позже» move an edge by a tenth of a second, and an edge with no room that way cannot
    /// move (E-recloop-4); a handle dragged takes its edge as far as an edge may go.
    func testAnEdgeMovesByATenthOfASecondAndStopsWhereItHasNoRoom() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        XCTAssertFalse(session.canNudge(.start, later: true), "no segment")
        session.player.hold(segment: RecordingSegment(start: 1_000, end: nil))
        XCTAssertFalse(session.canNudge(.start, later: true), "its end is still open")
        XCTAssertNil(session.wholeSegment)

        session.player.hold(segment: RecordingSegment(start: 1_000, end: 1_300))
        XCTAssertEqual(session.wholeSegment, 1_000..<1_300)
        session.nudge(.start, later: true)
        session.nudge(.end, later: false)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_100, end: 1_200))
        XCTAssertFalse(session.canNudge(.start, later: true), "the edges come no nearer than a tenth")
        XCTAssertFalse(session.canNudge(.end, later: false))
        XCTAssertTrue(session.canNudge(.start, later: false))
        XCTAssertTrue(session.canNudge(.end, later: true))
        XCTAssertEqual(session.moment(of: .start), 1_100)
        XCTAssertEqual(session.moment(of: .end), 1_200)

        session.moveEdge(.end, to: 9_000)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_100, end: 4_000), "no further than the recording's end")
        XCTAssertFalse(session.canNudge(.end, later: true))
        session.moveEdge(.start, to: -500)
        XCTAssertEqual(session.player.segment?.start, 0)
        XCTAssertFalse(session.canNudge(.start, later: false))
        session.moveEdge(.start, to: 3_990)
        XCTAssertEqual(session.player.segment?.start, 3_900, "the least segment from the other edge")
        XCTAssertEqual(session.exact(12_437), session.text.format("polkaRecording.exact", "0:12", "4"))
    }

    // MARK: - «Звук записи» (B-147)

    /// A setting is heard at once and kept by music-core, whose answer holds the limits (Andrei's: 12 semitones and
    /// 50 cents either way); «Сбросить» takes back the pitch alone, «Вернуть как в записи» all; and the piece's file
    /// has them for the next opening.
    func testTheSoundsSettingsAreHeardAtOnceKeptAndThereOnTheNextOpening() async throws {
        let opened = try await piece()
        let session = try await ready(opened)
        let settings = session.settings
        let player = session.player
        let limits = try XCTUnwrap(settings.work?.limits)
        XCTAssertEqual(limits.semitones, -12...12)
        XCTAssertEqual(limits.cents, -50...50)
        XCTAssertEqual(limits.pauses, [0, 1_000, 2_000, 3_000])
        XCTAssertEqual(settings.work?.sound.asRecorded, true)

        settings.set(.semitones(3))
        XCTAssertEqual(player.semitones, 3, "heard before music-core answers")
        settings.set(.cents(-20))
        settings.set(.pause(2_000))
        settings.set(.speed(70))
        XCTAssertEqual(player.tempo.percent, 70)
        await settings.kept()
        XCTAssertEqual(settings.work?.sound, RecordingWorkAnswer.Sound(speedPercent: 70, pauseMs: 2_000, semitones: 3, cents: -20, asRecorded: false))

        settings.set(.semitones(40))
        XCTAssertEqual(player.semitones, 12, "the player keeps the nearest it allows")
        await settings.kept()
        XCTAssertEqual(settings.work?.sound.semitones, 12, "and that is what music-core is sent")
        XCTAssertEqual(player.semitones, 12)

        settings.reset(pitchOnly: true)
        await settings.kept()
        XCTAssertEqual([player.semitones, player.cents, player.tempo.percent, player.lapPause], [0, 0, 70, 2_000], "«Сбросить»: the pitch alone")
        XCTAssertEqual(settings.work?.sound.asRecorded, false)

        await settings.save()
        session.disappeared()
        let again = try await ready(reopened(try XCTUnwrap(opened.file)))
        XCTAssertEqual(again.player.tempo.percent, 70, "the piece's file kept the speed")
        XCTAssertEqual(again.player.lapPause, 2_000)
        XCTAssertEqual(again.settings.work?.sound.asRecorded, false)
        again.settings.reset(pitchOnly: false)
        await again.settings.kept()
        XCTAssertEqual([again.player.tempo.percent, again.player.lapPause], [100, 0], "«Вернуть как в записи»")
        XCTAssertEqual(again.settings.work?.sound.asRecorded, true)
        again.disappeared()
    }

    /// Two changes made one after the other, before music-core has answered the first: the player keeps the later
    /// one all the way. The first answer, which holds the earlier value, is what the piece keeps for that instant, but
    /// it does not take the later change back from what is heard.
    func testOnlyTheLastAnswerOfMusicCoreDrivesThePlayer() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let settings = session.settings
        let player = session.player
        // Each answer as it comes: the semitones music-core keeps, and those heard before the answer is followed.
        var answered: [[Int]] = []
        let answers = settings.$work.dropFirst().sink { work in
            answered.append([work?.sound.semitones ?? 0, player.semitones])
        }
        defer { answers.cancel() }
        settings.set(.semitones(3))
        settings.set(.semitones(5))
        await settings.kept()
        XCTAssertEqual(answered, [[3, 5], [5, 5]], "the answer to the first change left the later one heard")
        XCTAssertEqual(player.semitones, 5)
        XCTAssertEqual(settings.work?.sound.semitones, 5)
    }

    /// A piece a later version saved is opened read-only (0026): its sound changes as any other's, and its file is
    /// not written.
    func testAPieceOpenedReadOnlyChangesTheSoundAndItsFileIsNotWritten() async throws {
        var opened = try await piece()
        opened.own?.readOnly = true
        let file = try XCTUnwrap(opened.file)
        let before = try Data(contentsOf: file)
        let session = try await ready(opened)
        XCTAssertTrue(session.settings.readOnly)
        session.settings.set(.speed(60))
        session.settings.set(.cents(15))
        await session.settings.kept()
        XCTAssertEqual(session.player.tempo.percent, 60)
        XCTAssertEqual(session.settings.work?.sound.cents, 15, "music-core holds it while the piece is open")
        await session.settings.save()
        session.disappeared()
        XCTAssertEqual(try Data(contentsOf: file), before)
    }

    /// The library opens a piece that is only its recording or only a PDF as it opens notes.
    func testTheLibraryOpensNotesARecordingAndAPdf() throws {
        let sound = OriginalEntry(id: "src_a", kind: "audio", shown: "a.m4a", fileName: "a.m4a", sha256: nil, bytes: nil, pages: nil, kept: "device", inFile: false, held: [])
        var summary = try XCTUnwrap(PieceSummary(answer: #"{"project": {"hasNotes": true}}"#))
        XCTAssertTrue(PolkaLibraryRoot.mayOpen(nil), "not read yet: opening it tells")
        XCTAssertTrue(PolkaLibraryRoot.mayOpen(summary))
        summary.hasNotes = false
        XCTAssertFalse(PolkaLibraryRoot.mayOpen(summary), "neither notes nor a PDF nor a recording")
        summary.originals = [sound]
        XCTAssertTrue(PolkaLibraryRoot.mayOpen(summary), "its recording alone")
        summary.document = true
        XCTAssertTrue(PolkaLibraryRoot.mayOpen(summary), "a PDF with a recording beside it")
        summary.originals = []
        XCTAssertTrue(PolkaLibraryRoot.mayOpen(summary), "a PDF alone")
    }
}
