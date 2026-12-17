import AVFoundation
import Combine
import XCTest
@testable import MotiffLab

/// The recording's screen (2.0 stage 2; brief 4.13.10; canvas B-145, B-118) as its session holds it, on a piece made
/// from a tone as «Добавить пьесу» makes one: the sound and the wave as it opens, the words of the place block and of
/// the line under the wave through «Отсюда» and «Досюда», what is said when the sound is not on this iPad, when the
/// recording ends and when the iPad's audio is taken, and which pieces the library opens.
@MainActor
final class PolkaRecordingSessionTests: XCTestCase {
    /// A piece that is only a recording of `seconds` of a tone, opened; its files and its sound go after the test.
    private func piece(seconds: Int = 4) async throws -> OpenPiece {
        let samples = (0..<Int(RecordingSound.sampleRate) * seconds).map { Int16(6_000 * sin(Double($0) * 2 * .pi * 330 / RecordingSound.sampleRate)) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("session-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let picked = folder.appendingPathComponent("By ear.wav")
        try RecordingSound.wav(samples[...]).write(to: picked)
        let project = try await RecordingPiece.make(picked, language: "en").get()
        let opened = try await OpenPiece.open(fileName: project.lastPathComponent, data: Data(contentsOf: project), language: "en").get()
        addTeardownBlock {
            try? FileManager.default.removeItem(at: folder)
            try? FileManager.default.removeItem(at: project)
            if let id = opened.own?.id { try? FileManager.default.removeItem(at: OriginalSounds.folder(project: id)) }
            _ = await MusicCore.run { MusicCore.close(piece: opened.id) }
        }
        return opened
    }

    /// A session whose sound is ready; the test shuts it.
    private func ready(seconds: Int = 4) async throws -> PolkaRecordingSession {
        let session = PolkaRecordingSession(piece: try await piece(seconds: seconds))
        await session.appeared()
        XCTAssertEqual(session.sound, .ready)
        return session
    }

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

    /// A piece that came from online has no sound here (0030): the screen says so and what to do, and nothing plays.
    func testAPieceWhoseSoundIsNotOnThisIPadSaysSoAndNothingPlays() async {
        let session = PolkaRecordingSession(piece: OpenPiece(id: 9_000_145, title: "Away", pages: [], timemap: "", recording: "src_gone"))
        await session.appeared()
        defer { session.disappeared() }
        XCTAssertEqual(session.sound, .missing)
        XCTAssertEqual(session.hint, session.text["polkaRecording.missing"])
        XCTAssertEqual(session.soundWaits, session.text["polkaRecording.missing.short"])
        session.play()
        session.markEdge()
        XCTAssertEqual(session.player.state, .stopped)
        XCTAssertNil(session.player.segment)
        XCTAssertNil(session.notice, "a press that cannot act says nothing more")
    }

    /// B-145: «Отсюда» puts the start where the sound is and the block reads «с 0:01», «конец ещё не задан»; a press that
    /// follows at once is dropped; «Досюда» closes the segment, «0:01–0:03», «отрезок записи», and «Повтор» is on.
    func testFromHereAndToHereMakeTheSegmentTheBlockAndTheHintSay() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let text = session.text
        session.place(at: 1_000)
        let moved = session.moves
        XCTAssertGreaterThan(moved, 0, "what shows the sound's place is drawn anew")

        session.markEdge()
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: nil))
        XCTAssertTrue(session.segmentOpen)
        XCTAssertEqual(session.placeWords?.name, text.format("polkaRecording.from", "0:01"))
        XCTAssertEqual(session.placeWords?.detail, text["polkaRecording.endOpen"])
        XCTAssertEqual(session.hint, text.format("polkaRecording.hint.open", "0:01"))

        session.place(at: 3_000)
        session.markEdge()
        XCTAssertTrue(session.segmentOpen, "a press within the gap of the one before is dropped")
        try await Task.sleep(for: .milliseconds(Int(RecordingMarkPresses.gap * 1000) + 50))
        session.markEdge()
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 1_000, end: 3_000))
        XCTAssertFalse(session.segmentOpen)
        XCTAssertTrue(session.player.cycle, "«Повтор» comes on with the end")
        XCTAssertEqual(session.placeWords?.name, text.format("polkaRecording.span", "0:01", "0:03"))
        XCTAssertEqual(session.placeWords?.detail, text["polkaRecording.segment"])
        XCTAssertNil(session.hint, "a whole segment needs no words")

        session.clearSegment()
        XCTAssertNil(session.player.segment)
        XCTAssertNil(session.placeWords)
        XCTAssertEqual(session.hint, text["polkaRecording.hint"])
    }

    /// Kit rules, «Уведомление»: a whole segment taken off, by «Снять выделение» or by «Отсюда» for the next one, is
    /// told with the way back, and «Вернуть прежнее» makes it the segment again; a start alone goes with no words.
    func testAWholeSegmentTakenOffComesBackFromItsNotice() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        let whole = RecordingSegment(start: 1_000, end: 3_000)
        let said = session.text.format("polkaPiece.cleared", session.text.format("polkaRecording.span", "0:01", "0:03"))
        session.player.hold(segment: whole)

        session.clearSegment()
        XCTAssertEqual(session.notice?.text, said)
        XCTAssertEqual(session.notice?.bringsBack, true)
        session.bringBack()
        XCTAssertEqual(session.player.segment, whole)
        XCTAssertNil(session.notice)

        session.place(at: 2_000)
        session.markEdge()
        XCTAssertEqual(session.player.segment, RecordingSegment(start: 2_000, end: nil), "«Отсюда» starts the next segment")
        XCTAssertEqual(session.notice?.text, said)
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

    func testTheSpeedStepsWithinItsRangeAndVoiceOversStepStaysInTheRecording() async throws {
        let session = try await ready()
        defer { session.disappeared() }
        session.stepTempo(by: -30)
        XCTAssertEqual(session.player.tempo.percent, 70)
        session.stepTempo(by: -100)
        XCTAssertEqual(session.player.tempo.percent, TempoReading.percentRange.lowerBound)
        session.step(later: false)
        XCTAssertEqual(session.player.heard, 0)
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
            for said in [text.format("polkaRecording.ended", play), text.format("polkaRecording.busy", play),
                         text.format("polkaRecording.interrupted", "0:12", play)] {
                XCTAssertTrue(said.contains(play), said)
                XCTAssertFalse(said.contains("▶"), said)
            }
        }
    }

    /// Stage 2: the library opens a piece that is only its recording as it opens notes; a PDF alone still has no screen.
    func testTheLibraryOpensNotesAndARecordingAndNotAPdfAlone() throws {
        XCTAssertTrue(PolkaLibraryRoot.opens(OpenPiece(id: 1, title: "Notes", pages: [], timemap: "")))
        XCTAssertTrue(PolkaLibraryRoot.opens(OpenPiece(id: 2, title: "By ear", pages: [], timemap: "", recording: "src_a")))
        XCTAssertFalse(PolkaLibraryRoot.opens(OpenPiece(id: 3, title: "Scan", pages: [], timemap: "", isDocument: true)))

        let sound = OriginalEntry(id: "src_a", kind: "audio", shown: "a.m4a", fileName: "a.m4a", sha256: nil, bytes: nil, pages: nil, kept: "device", inFile: false, held: [])
        var summary = try XCTUnwrap(PieceSummary(answer: #"{"project": {"hasNotes": true}}"#))
        XCTAssertTrue(PolkaLibraryRoot.mayOpen(nil), "not read yet: opening it tells")
        XCTAssertTrue(PolkaLibraryRoot.mayOpen(summary))
        summary.hasNotes = false
        XCTAssertFalse(PolkaLibraryRoot.mayOpen(summary), "neither notes nor a recording")
        summary.originals = [sound]
        XCTAssertTrue(PolkaLibraryRoot.mayOpen(summary), "its recording alone")
        summary.document = true
        XCTAssertFalse(PolkaLibraryRoot.mayOpen(summary), "a PDF with a recording beside it is a PDF piece")
    }
}
