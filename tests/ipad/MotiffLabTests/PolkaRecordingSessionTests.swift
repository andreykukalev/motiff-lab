import AVFoundation
import Combine
import XCTest
@testable import MotiffLab

/// The recording's screen (2.0 stage 2; brief 4.13.10; canvas B-145 to B-147, B-118) as its session holds it, on a
/// piece made from a tone as «Добавить пьесу» makes one: the sound and the wave as it opens, the words of the place
/// in the bar's middle and of the line under the wave as the edges are put, what is said when the sound is not on this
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
        XCTAssertNil(session.hint, "the screen does not say how to use it (ZV-01)")
    }

    /// Andrei's answer 4 of 18.12 (E-recscreen-33, E-polka-library-1): the recording opens where the musician stopped,
    /// paused, as the notes open at their resume point, and the library's row says it, «0:01»; heard to its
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
        XCTAssertEqual(card(), .nowhere, "never opened")
        first.place(at: 1_200)
        first.disappeared()
        XCTAssertEqual(ViewStates.recordingPlace(project, original, in: defaults), 1_200)
        XCTAssertEqual(card(), .recording("0:01"))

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

    /// VoiceOver's way to a segment (B-145, R-06): a start put at the cursor, the segment growing behind the cursor; the end closes it.
    /// The bar says its ends to the tenth and its length, «0:01,0 – 0:03,0 · 2,0 с» (ZV-29), with no name while it is no bookmark.
    func testTheEdgesAtTheCursorMakeTheSegmentTheBarSays() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let text = session.text
        func words(_ from: Int, _ to: Int) -> String {
            text.format("polkaRecording.segment.words", session.exact(from), session.exact(to), session.length(from: from, to: to))
        }
        session.place(at: 1_000)
        let moved = session.moves
        XCTAssertGreaterThan(moved, 0, "what shows the sound's place is drawn anew")

        session.markEdge(.start)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: nil))
        XCTAssertTrue(session.segmentOpen)
        XCTAssertEqual(session.placeWords?.detail, words(1_000, 1_000), "not grown yet")
        XCTAssertEqual(session.placeWords(at: 2_500)?.detail, words(1_000, 2_500), "grown to the cursor (R-06)")
        XCTAssertEqual(session.placeWords(at: 2_500)?.spoken, text.format("polkaRecording.open.spoken", session.exact(1_000)))

        session.place(at: 3_000)
        session.markEdge(.end)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000))
        XCTAssertFalse(session.segmentOpen)
        XCTAssertNil(session.placeWords?.mark)
        XCTAssertEqual(session.placeWords?.detail, words(1_000, 3_000))
        XCTAssertEqual(session.listenTitle, text["polkaRecording.segment.listen"], "the cursor is at its start")

        session.clearSegment()
        XCTAssertNil(session.player.segment)
        XCTAssertNil(session.placeWords)
        XCTAssertEqual(session.listenTitle, text["polkaRecording.listen"])
    }

    /// Kit rules, «Цикл» (test 48): on the first time, then as it was left on this iPad, for every recording; its button starts nothing.
    func testCycleIsRememberedOnThisIPadAndStartsNothing() async throws {
        let session = try await ready()
        XCTAssertTrue(session.player.cycle, "on the first time")
        session.toggleCycle()
        XCTAssertFalse(session.player.cycle)
        XCTAssertEqual(session.player.state, .stopped)
        session.disappeared()
        let other = try await ready()
        defer { other.disappeared() }
        XCTAssertFalse(other.player.cycle, "as it was left, in another recording too")
        other.player.hold(segment: RecordingSegment(start: 500, end: 900))
        XCTAssertFalse(other.player.cycle, "a segment does not turn it on")
    }

    /// Kit rules, «Запись: экран»: the pedal's way forward plays the segment from its start, also while it sounds; with none, nothing.
    func testThePedalPlaysTheSegmentFromItsStart() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        session.turn(later: true)
        XCTAssertEqual(session.player.state, .stopped)
        session.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        session.place(at: 3_500)
        session.turn(later: true)
        XCTAssertEqual(session.player.state, .playing)
        XCTAssertTrue((1_000..<1_500).contains(session.player.heard), "\(session.player.heard)")
        await until { session.player.heard > 1_600 }
        session.turn(later: true)
        XCTAssertEqual(session.player.state, .playing)
        XCTAssertTrue((1_000..<1_500).contains(session.player.heard), "again from its start (\(session.player.heard))")
    }

    /// Kit rules, «Запись: участок и закладки»: a touch of the segment while it sounds calls its signs, until the next Play.
    func testATouchOfTheSoundingSegmentCallsItsSigns() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        session.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        session.play()
        XCTAssertFalse(session.signsCalled)
        session.touch(at: 1_500)
        XCTAssertTrue(session.signsCalled)
        session.touch(at: 3_200)
        XCTAssertFalse(session.signsCalled, "beside the segment")
        session.touch(at: 1_500)
        session.play()
        XCTAssertFalse(session.signsCalled)
    }

    /// Kit rules, «Сообщение»: a whole segment taken off, by its cross or by the next one's start, is
    /// told with the way back, and «Вернуть» makes it the segment again; a start alone goes with no words.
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
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 2_000, end: nil), "a start begins the next segment")
        XCTAssertEqual(session.notice?.text, said)
        XCTAssertEqual(session.notice?.backTitle, session.text["polkaRecording.bringBack"], "«Вернуть»")
        session.bringBack()
        XCTAssertEqual(session.player.segment, whole)

        session.player.hold(segment: RecordingSegment(start: 500, end: nil))
        session.clearSegment()
        XCTAssertNil(session.player.segment)
        XCTAssertNil(session.notice, "a start alone goes with no words")
    }

    /// Brief 6.6 and 6.5: the audio taken by a call is said under the wave for as long as it is so; the musician's next press takes the words away.
    func testTheRecordingsEndAndAnInterruptionAreSaidUntilTheMusicianActs() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let text = session.text
        session.toggleCycle()
        session.place(at: 3_700)
        session.play()
        XCTAssertEqual(session.player.state, .playing)
        await until { session.player.state == .stopped }
        XCTAssertNil(session.hint, "the end is no trouble")

        session.play()
        await until { session.player.heard > 100 }
        NotificationCenter.default.post(name: AVAudioSession.interruptionNotification, object: nil,
                                        userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue])
        await Task.yield()
        XCTAssertEqual(session.player.state, .stopped)
        XCTAssertEqual(session.hint, text.format("polkaRecording.interrupted", SourceLayers.duration(session.player.heard), session.listenTitle))
        XCTAssertEqual(session.hint?.contains(text["polkaRecording.listen"]), true)
        session.step(later: true)
        XCTAssertNil(session.hint, "a move of the sound takes the words away")
    }

    /// Kit rules, 18.12: VoiceOver moves the cursor a tenth of a second, within the recording.
    func testTheSpeedStepsWithinItsRangeAndVoiceOversStepIsATenthWithinTheRecording() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        // The shelf's speed writes through the keeper (PolkaSpeedControl), heard at once and held within the range.
        session.settings.set(.speed(70))
        XCTAssertEqual(session.player.tempo.percent, 70)
        session.settings.set(.speed(RecordingSpeed.range.lowerBound - 5))
        XCTAssertEqual(session.player.tempo.percent, RecordingSpeed.range.lowerBound)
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

    /// «Чуть раньше» and «Чуть позже» move an edge by a tenth of a second, as far as it has room
    /// (E-recloop-4); a handle dragged takes its edge as far as an edge may go.
    func testAnEdgeMovesByATenthOfASecondAndStopsWhereItHasNoRoom() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        session.player.hold(segment: RecordingSegment(start: 1_000, end: nil))
        XCTAssertNil(session.wholeSegment)

        session.player.hold(segment: RecordingSegment(start: 1_000, end: 1_300))
        XCTAssertEqual(session.wholeSegment, 1_000..<1_300)
        session.edges.nudge(.start, later: true)
        session.edges.nudge(.end, later: false)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_100, end: 1_200))
        XCTAssertEqual(session.edges.moment(of: .start), 1_100)
        XCTAssertEqual(session.edges.moment(of: .end), 1_200)

        session.edges.move(.end, to: 9_000)
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_100, end: 4_000), "no further than the recording's end")
        session.edges.move(.start, to: -500)
        XCTAssertEqual(session.player.segment?.start, 0)
        session.edges.move(.start, to: 3_990)
        XCTAssertEqual(session.player.segment?.start, 3_900, "the least segment from the other edge")
        XCTAssertEqual(session.exact(12_437), session.text.format("polkaRecording.exact", "0:12", "4"))
    }

    // MARK: - «Звук записи» (B-147)

    /// A setting is heard at once and kept by music-core, whose answer holds the limits (Andrei's: 12 semitones and
    /// 50 cents either way), and the piece's file has them for the next opening.
    func testTheSoundsSettingsAreHeardAtOnceKeptAndThereOnTheNextOpening() async throws {
        let opened = try await piece()
        let session = try await ready(opened)
        let settings = session.settings
        let player = session.player
        let limits = try XCTUnwrap(settings.work?.limits)
        XCTAssertEqual(limits.semitones, -12...12)
        XCTAssertEqual(limits.cents, -50...50)
        XCTAssertEqual(settings.work?.sound.asRecorded, true)

        settings.set(.semitones(3))
        XCTAssertEqual(player.shaping.semitones, 3, "heard before music-core answers")
        settings.set(.cents(-20))
        settings.set(.speed(70))
        XCTAssertEqual(player.tempo.percent, 70)
        await settings.kept()
        XCTAssertEqual(settings.work?.sound, RecordingWorkAnswer.Sound(speedPercent: 70, pauseMs: 0, semitones: 3, cents: -20, asRecorded: false))

        settings.set(.semitones(40))
        XCTAssertEqual(player.shaping.semitones, 12, "the player keeps the nearest it allows")
        await settings.kept()
        XCTAssertEqual(settings.work?.sound.semitones, 12, "and that is what music-core is sent")
        XCTAssertEqual(player.shaping.semitones, 12)

        await settings.save()
        session.disappeared()
        let again = try await ready(reopened(try XCTUnwrap(opened.file)))
        XCTAssertEqual([again.player.tempo.percent, again.player.shaping.semitones, again.player.shaping.cents], [70, 12, -20], "the piece's file kept them")
        again.disappeared()
    }

    /// E-recsound-2: a pause between laps kept by an older version is not heard: nothing on the screen would end it.
    func testAPauseAnOlderVersionKeptIsNotHeard() async throws {
        let opened = try await piece()
        let recording = try XCTUnwrap(opened.recording)
        _ = await MusicCore.run { MusicCore.call(piece: opened.id, "recording.sound.set", facadeRequest(["original": recording, "pauseMs": 2_000])) }
        let session = try await ready(opened)
        defer { session.disappeared() }
        XCTAssertEqual(session.settings.work?.sound.pauseMs, 2_000)
        XCTAssertEqual(session.player.lapPause, 0)
    }

    /// E-recsound-1: «EQ» and the bass an octave up are there again as the recording opens on this iPad, and not in another.
    func testTheBalanceIsKeptOnThisIPadForItsRecording() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "balance-\(UUID().uuidString)"))
        let opened = try await piece()
        let session = try await ready(opened, defaults: defaults)
        session.player.shaping.tone = RecordingTone(-40)
        session.player.shaping.bassUp = true
        session.disappeared()
        let again = try await ready(opened, defaults: defaults)
        XCTAssertEqual(again.player.shaping.tone, RecordingTone(-40))
        XCTAssertTrue(again.player.shaping.bassUp)
        again.disappeared()
        let other = try await ready(piece(), defaults: defaults)
        XCTAssertEqual(other.player.shaping.tone, .asRecorded)
        XCTAssertFalse(other.player.shaping.bassUp)
        other.disappeared()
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
            answered.append([work?.sound.semitones ?? 0, player.shaping.semitones])
        }
        defer { answers.cancel() }
        settings.set(.semitones(3))
        settings.set(.semitones(5))
        await settings.kept()
        XCTAssertEqual(answered, [[3, 5], [5, 5]], "the answer to the first change left the later one heard")
        XCTAssertEqual(player.shaping.semitones, 5)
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
        XCTAssertTrue(PolkaLibraryScreen.mayOpen(nil), "not read yet: opening it tells")
        XCTAssertTrue(PolkaLibraryScreen.mayOpen(summary))
        summary.hasNotes = false
        XCTAssertFalse(PolkaLibraryScreen.mayOpen(summary), "neither notes nor a PDF nor a recording")
        summary.originals = [sound]
        XCTAssertTrue(PolkaLibraryScreen.mayOpen(summary), "its recording alone")
        summary.document = true
        XCTAssertTrue(PolkaLibraryScreen.mayOpen(summary), "a PDF with a recording beside it")
        summary.originals = []
        XCTAssertTrue(PolkaLibraryScreen.mayOpen(summary), "a PDF alone")
    }
}
