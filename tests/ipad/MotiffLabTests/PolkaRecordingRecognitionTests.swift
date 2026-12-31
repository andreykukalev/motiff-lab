import XCTest

@testable import MotiffLab

/// «Распознать» on the recording's screen (brief 4.12; canvas ZV-38, B-153, B-154): only the segment is sent, its bars show in place of the
/// wave, a bar goes round and gives the segment and «Цикл» back, a result is kept with the musician's chords, and the wave comes back.
@MainActor
final class PolkaRecordingRecognitionTests: RecordingSessionTestCase {
    private let account = Account(options: nil)
    private var root: URL!
    private var sent: [Range<Int>?] = []
    private var told: [PolkaSessionNotice] = []

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("Reads-\(UUID().uuidString)", isDirectory: true)
        (sent, told) = ([], [])
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: root) }

    /// Two chords, each over its bass, in 2 s.
    private var chords: HeardRecording {
        HeardMidi.recording([(40, 0, 950), (64, 0, 950), (67, 0, 950), (71, 0, 950), (45, 1_000, 1_950), (64, 1_000, 1_950), (69, 1_000, 1_950), (72, 1_000, 1_950)], milliseconds: 2_000)
    }

    private func open(_ session: PolkaRecordingSession, _ answer: RecordingReading.Heard? = nil) -> (PolkaRecordingRecognition, PolkaPieceMaterials) {
        let heard = answer ?? .success(chords)
        let reading = RecordingReading { [weak self] _, stretch, _, _, _ in
            self?.sent.append(stretch)
            return heard
        }
        let stretches = PolkaStretchReadings(reading: reading, store: RecordingReads(root: root))
        stretches.tell = { [weak self] in self?.told.append($0) }
        let recognition = PolkaRecordingRecognition(stretches: stretches)
        let materials = PolkaPieceMaterials(piece: session.piece, hearing: reading)
        recognition.take(session, materials)
        return (recognition, materials)
    }

    func testTheSegmentsBarsShowInPlaceOfTheWave() async throws {
        let session = try await ready()
        let (recognition, materials) = open(session)
        recognition.send(account)
        XCTAssertNil(recognition.reading.asked, "no segment, nothing to send")

        session.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        recognition.panelOpen = true
        recognition.send(account)
        await until { recognition.shown != nil }
        XCTAssertEqual(sent, [1_000..<3_000], "the segment alone")
        let shown = try XCTUnwrap(recognition.shown)
        XCTAssertFalse(shown.answer.bars.isEmpty)
        XCTAssertTrue(shown.answer.bars.allSatisfy { $0.startMs >= 1_000 && $0.endMs <= 3_000 }, "in the recording's own time")
        XCTAssertTrue(materials.onNotes, "«Ноты» is the side chosen")
        materials.showOriginal()
        XCTAssertNil(recognition.shown)
        XCTAssertFalse(materials.onNotes)
        XCTAssertEqual(session.wholeSegment, 1_000..<3_000)
        XCTAssertNotNil(recognition.kept, "touched again it opens as it was")
        session.disappeared()
    }

    func testABarGoesRoundAndGivesTheSegmentBack() async throws {
        let session = try await ready()
        let (recognition, _) = open(session)
        session.player.turnCycle(false)
        session.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        recognition.panelOpen = true
        recognition.send(account)
        await until { recognition.shown != nil }
        let bar = try XCTUnwrap(recognition.shown?.answer.bars.first)
        recognition.choose(bar)
        XCTAssertEqual(session.wholeSegment, bar.stretch)
        XCTAssertTrue(session.player.cycle)
        recognition.segmentChanged(to: session.wholeSegment)
        XCTAssertNotNil(recognition.shown)
        recognition.choose(bar)
        XCTAssertEqual(session.wholeSegment, 1_000..<3_000)
        XCTAssertFalse(session.player.cycle, "as the musician had it")

        recognition.choose(bar)
        session.player.hold(segment: RecordingSegment(start: 0, end: 500))
        recognition.segmentChanged(to: session.wholeSegment)
        XCTAssertNil(recognition.shown, "another segment is of the wave")
        XCTAssertEqual(session.wholeSegment, 0..<500)
        XCTAssertFalse(session.player.cycle)
        session.disappeared()
    }

    func testTheMusiciansChordIsKeptAndTakenBack() async throws {
        let session = try await ready()
        let (recognition, _) = open(session)
        session.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        recognition.panelOpen = true
        recognition.send(account)
        await until { recognition.shown != nil }
        let bar = try XCTUnwrap(recognition.shown?.answer.bars.first)
        recognition.choose(bar)
        recognition.correct("Em9")
        XCTAssertEqual(recognition.chord(of: bar)?.name, "Em9")
        XCTAssertEqual(recognition.chord(of: bar)?.own, true)
        let project = try XCTUnwrap(session.piece.own?.id), original = try XCTUnwrap(session.original)
        XCTAssertEqual(RecordingReads(root: root).reads(of: original, in: project).map(\.chords), [[bar.startMs: "Em9"]])
        recognition.correct("")
        XCTAssertEqual(recognition.chord(of: bar)?.name, bar.chord)
        session.disappeared()
    }

    /// The screen gives way to the notes while the segment is read: the next one has the result, and it is told.
    func testAResultComesToTheNextScreenOfTheRecording() async throws {
        let session = try await ready(), next = try await ready(session.piece, original: session.original)
        var goOn = false
        let reading = RecordingReading { [chords] _, _, _, _, _ in
            while !goOn { try? await Task.sleep(for: .milliseconds(5)) }
            return .success(chords)
        }
        let stretches = PolkaStretchReadings(reading: reading, store: RecordingReads(root: root))
        stretches.tell = { [weak self] in self?.told.append($0) }
        let materials = PolkaPieceMaterials(piece: session.piece, hearing: reading)
        let first = PolkaRecordingRecognition(stretches: stretches), second = PolkaRecordingRecognition(stretches: stretches)
        first.take(session, materials)
        first.panelOpen = true
        session.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        first.send(account)
        await until { reading.asked != nil }
        first.panelOpen = false
        second.take(next, materials)
        next.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        XCTAssertNil(second.kept)
        goOn = true
        await until { !self.told.isEmpty }
        XCTAssertNotNil(second.kept)
        XCTAssertEqual(told.count, 1)
        next.disappeared()
        session.disappeared()
    }

    /// A piece of the stack comes back with its screen as it stood, another's having been made since: what it asks for comes to it.
    func testAResultComesToTheScreenThatAskedAfterAnotherWasMade() async throws {
        let session = try await ready()
        let reading = RecordingReading { [chords] _, _, _, _, _ in .success(chords) }
        let stretches = PolkaStretchReadings(reading: reading, store: RecordingReads(root: root))
        let materials = PolkaPieceMaterials(piece: session.piece, hearing: reading)
        let mine = PolkaRecordingRecognition(stretches: stretches), others = PolkaRecordingRecognition(stretches: stretches)
        mine.take(session, materials)
        others.take(PolkaRecordingSession(piece: session.piece, original: "another"), materials)
        session.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        mine.panelOpen = true
        mine.send(account)
        await until { mine.shown != nil }
        XCTAssertNotNil(mine.shown)
        session.disappeared()
    }

    /// Read again, the bars have the musician's chords; one whose bar is gone is told, never lost.
    func testTheMusiciansChordsGoOverToTheNextReading() {
        func bar(_ start: Int, _ end: Int) -> RecordingBarsAnswer.Bar {
            RecordingBarsAnswer.Bar(number: nil, startMs: start, endMs: end, chord: nil, melody: nil, bass: nil)
        }
        var read = RecordingRead(0..<4_000, heard: [:], entered: [:], key: nil)
        let homeless = read.carry([0: "Em", 1_050: "Am", 1_900: "D7", 3_000: "G"], onto: [bar(0, 1_000), bar(1_000, 3_000), bar(3_000, 4_000)])
        XCTAssertEqual(homeless.map(\.value), ["D7"])
        XCTAssertEqual(read.chords, [0: "Em", 1_000: "Am", 1_900: "D7", 3_000: "G"])
    }

    func testAFailureIsSaidInThePanelOrOnTheLine() async throws {
        let session = try await ready()
        let (recognition, _) = open(session, .failure(RecordingProblem("No network")))
        session.player.hold(segment: RecordingSegment(start: 1_000, end: 3_000))
        recognition.panelOpen = true
        recognition.send(account)
        await until { recognition.problem != nil }
        XCTAssertEqual(recognition.problem, "No network")
        XCTAssertEqual(told, [])
        recognition.panelOpen = false
        recognition.send(account)
        XCTAssertNil(recognition.problem, "asked again")
        await until { !self.told.isEmpty }
        XCTAssertEqual(told.map(\.detail), ["No network"])
        XCTAssertNil(recognition.kept)
        session.disappeared()
    }
}
