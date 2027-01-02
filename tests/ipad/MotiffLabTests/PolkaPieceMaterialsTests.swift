import Combine
import SwiftUI
import XCTest
@testable import MotiffLab

/// The reading of a PDF's notes at any stage.
@MainActor
private final class StagedReading: PolkaNotesReading {
    @Published var stage: PolkaNotesStage = .none
    private(set) var stops = 0
    var isSent = false
    var failed: String?
    func stop() { stops += 1 }
    func trouble(_ text: UIText) -> String? { failed }
}

/// Other notes that open, or do not, as their owner answers.
@MainActor
private final class StagedOthers: PolkaOtherNotesOpening {
    var opens = true
    private(set) var steps: [String] = []
    func open(_ source: PolkaPieceSource) async -> Bool {
        steps.append("open " + source.id)
        return opens
    }
    func leave() async { steps.append("leave") }
    func forget() { steps.append("forget") }
}

/// A piece's sources and which of them is on its screen (brief of 29.12, part 9; canvas B-75, B-124, B-10; `PolkaPieceSource`,
/// `PolkaPieceMaterials`): what the list has, what stands in the pair of the top bar, where another source opens, and what a recording
/// over the notes does to them (`PolkaPieceSession.coverNotes`).
@MainActor
final class PolkaPieceMaterialsTests: XCTestCase {
    private func original(_ id: String, kind: String = "audio", state: String = "here", hidden: Bool = false, pages: Int? = nil) -> SourceLayers.Original {
        SourceLayers.Original(id: id, kind: kind, shown: "Take \(id)", fileName: "\(id).m4a", state: state, removedAt: nil, kept: "device",
                              pages: pages, durationMs: kind == "audio" ? 161_000 : nil, hidden: hidden, notes: [], pageMarks: 0)
    }

    private var pdf: SourceLayers.Original { original(OriginalEntry.documentId, kind: "pdf", pages: 5) }

    /// The piece's `originals`, with the main notes of `operation` made from the original `of`, and other notes from `others`.
    private func layers(_ originals: [SourceLayers.Original], from operation: String = "import", of: String? = nil, others: String? = nil) -> SourceLayers {
        func notes(_ id: String, _ role: String, _ op: String, _ original: String?) -> SourceLayers.Notes {
            SourceLayers.Notes(id: id, role: role, name: nil, op: op, engine: nil, at: nil, original: original, state: nil, edits: 0, taken: 0, hidden: false)
        }
        var layers = SourceLayers()
        layers.working = "notes_1"
        layers.notes = [notes("notes_1", "working", operation, of)] + (others.map { [notes("notes_2", "other", "audioRecognition", $0)] } ?? [])
        layers.originals = originals
        return layers
    }

    private func summary(hasNotes: Bool = true, originals: [String: String]) throws -> PieceSummary {
        let listed = originals.sorted { $0.key < $1.key }.map { #"{"id":"\#($0.key)","kind":"\#($0.value)","fileName":"\#($0.key)","shown":"\#($0.key)"}"# }
        let pdf = originals[OriginalEntry.documentId] != nil
        return try XCTUnwrap(PieceSummary(answer: #"{"project":{"id":"p","hasNotes":\#(hasNotes),"document":\#(pdf),"documentPages":[0,1920],"originals":[\#(listed.joined(separator: ","))]}}"#))
    }

    private func materials(document: Bool = false, own: PieceSummary? = nil) -> PolkaPieceMaterials {
        PolkaPieceMaterials(piece: OpenPiece(id: 9_000_010, title: "Both", pages: [], timemap: "", isDocument: document, own: own))
    }

    /// The stack read at sight in a row: a recording over the notes gives way to them, a PDF stays.
    func testThePagesToReadAtSightTakeARecordingsPlace() async throws {
        let materials = materials(own: try summary(originals: ["a": "audio", OriginalEntry.documentId: "pdf"]))
        materials.take(layers([pdf, original("a")]))
        materials.show(recording: "a")
        await until { materials.on == .recording("a") }
        materials.showPages()
        await until { materials.on == .notes }
        XCTAssertEqual(materials.on, .notes)
        materials.showPdf()
        await until { materials.on == .pdf }
        materials.showPages()
        XCTAssertEqual(materials.on, .pdf)
    }

    func testNotesFromAFileAloneHaveNoPairAndOneButtonBesideARecording() {
        let materials = materials()
        XCTAssertFalse(materials.paired, "nothing read yet")
        materials.take(layers([original("gone", state: "removed"), original("put-away", hidden: true)]))
        XCTAssertFalse(materials.paired, "a removed recording and a hidden one are not shown")
        materials.take(layers([original("a")]))
        XCTAssertTrue(materials.paired)
        XCTAssertEqual(materials.sources.map(\.kind), [.notes, .recording])
        XCTAssertEqual(materials.open?.kind, .notes)
        XCTAssertEqual(materials.shownTitle, materials.text["polkaPiece.materials.notes"])
    }

    /// The notes are of the source they were made from; a PDF beside a file's notes is the same piece on paper.
    func testTheMainNotesBelongToTheirSource() {
        func mains(_ layers: SourceLayers, document: Bool) -> [String] {
            PolkaPieceSource.all(layers, document: document, notes: true).filter(\.main).map(\.id)
        }
        let both = [pdf, original("a"), original("b")]
        XCTAssertEqual(mains(layers(both, from: "pdfRecognition", of: OriginalEntry.documentId), document: true), [OriginalEntry.documentId])
        XCTAssertEqual(mains(layers(both), document: true), [OriginalEntry.documentId])
        XCTAssertEqual(mains(layers(both, from: "audioRecognition", of: "b"), document: true), ["b"])
        XCTAssertEqual(mains(layers(both, from: "audioRecognition"), document: true), ["a"], "of a recording not named")
        XCTAssertEqual(mains(layers([original("a")]), document: false), [PolkaPieceSource.notesId])
        XCTAssertEqual(PolkaPieceSource.all(layers(both), document: true, notes: true).map(\.id), [OriginalEntry.documentId, "a", "b"], "the PDF first")
    }

    /// Notes read or heard are never named as a file's, nor given to a source they were not made from.
    func testNotesWhoseSourceIsNotHereAreAloneAndNamedByHowTheyCame() {
        let materials = materials()
        let text = materials.text
        for (operation, name) in [("import", "notes.file"), ("pdfRecognition", "notes.scan"), ("audioRecognition", "notes.recording"), ("other", "notes")] {
            materials.take(layers([original("a")], from: operation, of: operation == "audioRecognition" ? "gone" : nil))
            XCTAssertEqual(materials.sources.map(\.kind), [.notes, .recording], operation)
            XCTAssertEqual(materials.name(of: materials.sources[0]), text["polkaPiece.materials." + name], operation)
        }
        for lost in [original("lost", hidden: true), original("lost", state: "removed")] {
            let sources = PolkaPieceSource.all(layers([pdf, original("a"), lost], from: "audioRecognition", of: "lost"), document: true, notes: true)
            XCTAssertEqual(sources.map(\.id), [PolkaPieceSource.notesId, OriginalEntry.documentId, "a"])
            XCTAssertEqual(sources.map(\.main), [true, false, false])
        }
    }

    /// The pair stands from the first frame, by what the piece's own summary says.
    func testThePairStandsBeforeTheSourcesAreRead() throws {
        let read = materials(own: try summary(originals: [OriginalEntry.documentId: "pdf", "a": "audio"]))
        XCTAssertEqual(read.sources.map(\.kind), [.pdf, .recording])
        XCTAssertEqual(read.sources.map(\.main), [true, false])
        XCTAssertTrue(read.paired)
        let scanned = materials(document: true, own: try summary(hasNotes: false, originals: [OriginalEntry.documentId: "images"]))
        XCTAssertEqual(scanned.on, .pdf)
        XCTAssertEqual(scanned.shownTitle, scanned.text["polkaPiece.source.photos"])
        XCTAssertTrue(scanned.paired)
        XCTAssertEqual(scanned.sources.count, 1, "no arrow")
    }

    /// #1438, step 4: a recording added to a piece that is only a PDF is its second source, and shows over the pages.
    func testARecordingAddedToAPdfAloneIsItsSecondSource() throws {
        let materials = materials(document: true, own: try summary(hasNotes: false, originals: [OriginalEntry.documentId: "pdf"]))
        var layers = SourceLayers()
        layers.originals = [pdf, original("a")]
        materials.take(layers)
        XCTAssertEqual(materials.sources.map(\.kind), [.pdf, .recording])
        XCTAssertFalse(materials.sources.contains(where: \.main))
        materials.show(recording: "a")
        XCTAssertEqual(materials.open?.id, "a")
        XCTAssertEqual(materials.notes(of: materials.sources[1]), .none, "«Распознать»")
        XCTAssertNil(materials.why(materials.sources[1]))
        materials.showNotes()
        XCTAssertEqual(materials.shown, "a", "there are no notes")
        materials.choose(materials.sources[0])
        XCTAssertEqual(materials.on, .pdf)
    }

    /// #1156: a recording is read whichever side of the piece shows, and one whose sound is elsewhere cannot be.
    func testARecordingsNotesAreFollowedWhileTheyAreRead() async throws {
        let sounds = FileManager.default.temporaryDirectory.appendingPathComponent("Heard-\(UUID().uuidString)", isDirectory: true)
        let folder = OriginalSounds.folder(project: "p", in: sounds)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: sounds) }
        try Data([1]).write(to: folder.appendingPathComponent("a.wav"))
        let hearing = RecordingReading(sounds: sounds) { _, _, _, _, progress in
            progress(.hearing(done: 1, count: 4, again: false))
            try? await Task.sleep(for: .seconds(30))
            return .failure(RecordingProblem(""))
        }
        let piece = OpenPiece(id: 9_000_012, title: "Heard", pages: [], timemap: "", isDocument: false, own: try summary(originals: ["a": "audio"]))
        let materials = PolkaPieceMaterials(piece: piece, hearing: hearing)
        materials.take(layers([original("a"), original("b", state: "onAnotherDevice")]))
        let (here, away) = (materials.sources[1], materials.sources[2])
        XCTAssertEqual(materials.notes(of: here), .none)
        XCTAssertEqual(materials.notes(of: away), .away)
        XCTAssertNotNil(materials.why(away))
        let task = Task { await hearing.read(.init(project: "p", original: "a"), account: Account(options: nil), text: materials.text) { _ in } }
        await until { materials.notes(of: here) == .reading(page: 1, count: 4) }
        XCTAssertEqual(materials.notes(of: here), .reading(page: 1, count: 4))
        XCTAssertEqual(materials.notes(of: away), .away, "not this one")
        materials.readings.stop(here)?()
        XCTAssertEqual(materials.notes(of: here), .none)
        await task.value
    }

    /// #1438: the pair's second button through the reading of a PDF's notes, and the notes that come while the recording is on.
    func testThePairFollowsTheReadingOfThePdfsNotes() throws {
        let reading = StagedReading()
        let piece = OpenPiece(id: 9_000_011, title: "Read", pages: [], timemap: "", isDocument: true,
                              own: try summary(hasNotes: false, originals: [OriginalEntry.documentId: "pdf", "a": "audio"]))
        let materials = PolkaPieceMaterials(piece: piece, reading: reading)
        var (told, opened) = (0, 0)
        let watching = materials.objectWillChange.sink { told += 1 }
        defer { watching.cancel() }
        materials.opensRead = { opened += 1 }
        let pdf = materials.sources[0]
        XCTAssertEqual(materials.notes(of: pdf), .none)
        XCTAssertNil(materials.readings.stop(materials.sources[0]))

        reading.stage = .queued
        XCTAssertEqual(told, 1, "the pair is drawn anew with the reading")
        XCTAssertEqual(materials.notes(of: pdf), .queued)
        XCTAssertNotNil(materials.readings.stop(materials.sources[0]), "taken out of the queue")
        reading.stage = .reading(page: 3, count: 5, stoppable: true)
        XCTAssertEqual(materials.notes(of: pdf), .reading(page: 3, count: 5))
        materials.readings.stop(materials.sources[0])?()
        XCTAssertEqual(reading.stops, 1)
        reading.stage = .reading(page: 5, count: 5, stoppable: false)
        XCTAssertNil(materials.readings.stop(materials.sources[0]), "every page is read")
        reading.stage = .refused
        XCTAssertEqual(materials.notes(of: pdf), .refused)

        materials.show(recording: "a")
        reading.stage = .ready
        XCTAssertEqual(materials.shown, "a", "the recording stays on the screen")
        materials.choose(pdf)
        XCTAssertEqual(materials.on, .pdf)
        XCTAssertEqual(materials.notes(of: pdf), .ready)
        materials.choose(pdf)
        XCTAssertEqual([materials.on == .pdf, opened == 0], [true, true], "the open source chosen again changes nothing")
        materials.showNotes()
        XCTAssertEqual(opened, 1, "the piece opens again with its notes")
    }

    func testARecordingChosenIsShownAndTheNotesComeBack() {
        let materials = materials()
        let away = original("away", state: "onAnotherDevice")
        materials.take(layers([original("a"), away]))
        XCTAssertNil(materials.shown)
        materials.show(recording: "nobody")
        XCTAssertNil(materials.shown, "only a recording of the piece")
        materials.choose(materials.sources[1])
        XCTAssertEqual(materials.shown, "a", "a source without notes opens itself")
        XCTAssertEqual(materials.shownTitle, materials.text["polkaRecording.badge"])
        materials.show(recording: "away")
        XCTAssertEqual(materials.shown, "away", "one whose sound is elsewhere opens too: its screen says so")
        XCTAssertEqual(materials.size(of: materials.sources[1]), "2:41")
        XCTAssertEqual(materials.size(of: materials.sources[2]), "2:41 · " + materials.text["polkaRecording.missing.short"])
        materials.choose(materials.sources[0])
        XCTAssertEqual(materials.on, .notes)
    }

    /// #1444: from notes another source opens on its notes, from itself on itself; they take each other's place through the main ones.
    func testNotesOfAnotherSourceOpenOnTheNotesSide() async {
        let materials = materials(), others = StagedOthers()
        materials.otherNotes = others
        materials.take(layers([original("a"), original("b")], others: "a"))
        let (main, recording, bare) = (materials.sources[0], materials.sources[1], materials.sources[2])
        XCTAssertEqual(materials.notes(of: recording), .others)
        XCTAssertNil(materials.why(recording), "they open")

        materials.choose(recording)
        XCTAssertTrue(materials.onNotes)
        await until { materials.on == .others("a") }
        XCTAssertEqual(materials.on, .others("a"))
        XCTAssertEqual([materials.open?.id, materials.shown], ["a", nil])
        XCTAssertEqual(materials.shownTitle, materials.text["polkaPiece.materials.notes"])

        materials.showOriginal()
        XCTAssertEqual(materials.shown, "a", "its own side")
        await until { others.steps.last == "forget" }
        XCTAssertEqual(others.steps, ["open a", "leave", "forget"])
        materials.choose(main)
        XCTAssertEqual(materials.on, .notes)

        materials.choose(recording)
        await until { materials.on == .others("a") }
        materials.choose(main)
        await until { materials.on == .notes }
        XCTAssertEqual(others.steps.suffix(3), ["open a", "leave", "forget"], "the main notes at the bar of the others")

        materials.choose(bare)
        XCTAssertEqual(materials.shown, "b", "no notes: itself")
        others.opens = false
        materials.showNotes(of: recording)
        XCTAssertTrue(materials.onNotes, "the side is chosen at the touch")
        await until { !materials.onNotes }
        XCTAssertEqual(materials.shown, "b", "they did not open: what was there stays")
    }

    /// Notes made the main ones leave those before them in the list, whichever source they were of.
    func testEveryNotesOfThePieceCanBeOpened() {
        func all(_ working: (op: String, original: String?), _ other: (op: String, original: String?), document: Bool) -> [PolkaPieceSource] {
            func notes(_ id: String, _ role: String, _ made: (op: String, original: String?)) -> SourceLayers.Notes {
                SourceLayers.Notes(id: id, role: role, name: nil, op: made.op, engine: nil, at: nil, original: made.original, state: nil, edits: 0, taken: 0,
                                   hidden: false)
            }
            var read = layers(document ? [pdf, original("a")] : [original("a")])
            read.notes = [notes("notes_1", "working", working), notes("notes_2", "other", other)]
            return PolkaPieceSource.all(read, document: document, notes: true)
        }
        let heard = (op: "audioRecognition", original: String?("a")), file = (op: "import", original: String?.none)
        let read = (op: "pdfRecognition", original: String?(OriginalEntry.documentId))
        let alone = all(heard, file, document: false)
        XCTAssertEqual(alone.map(\.id), ["a", "notes_2"], "the file's notes stand alone")
        XCTAssertEqual([alone[1].kind == .notes, alone[1].main, alone[1].others?.id == "notes_2"], [true, false, true])
        XCTAssertEqual(all(heard, file, document: true).first?.others?.id, "notes_2", "a file's notes are its PDF's")
        XCTAssertEqual(all(read, file, document: true).map(\.id), [OriginalEntry.documentId, "a", "notes_2"], "the PDF opens its main notes")
        XCTAssertEqual(all(file, heard, document: true).map { $0.others?.id }, [nil, "notes_2"])
    }

    /// A piece with no main notes opens no others: its PDF's side is «Распознать» (IN-18), and nothing stands for the others.
    func testWithoutMainNotesTheOthersOpenNowhere() {
        let left = layers([original(OriginalEntry.documentId, kind: "pdf")], of: OriginalEntry.documentId, others: OriginalEntry.documentId)
        let sources = PolkaPieceSource.all(left, document: true, notes: false)
        XCTAssertEqual(sources.map(\.kind), [.pdf])
        XCTAssertNil(sources.first?.others)
    }

    func testTheListSaysWhatNotesASourceHas() {
        let materials = materials(document: true)
        XCTAssertEqual(materials.notes(of: materials.sources[0]), .away, "nowhere to keep them")
        let notes = self.materials()
        notes.take(layers([original("a")]))
        XCTAssertEqual(notes.state(of: notes.sources[0]), notes.text["polkaPiece.source.state.there"])
        notes.doubtful = { 6 }
        XCTAssertEqual(notes.state(of: notes.sources[0]), notes.text.count("polkaPiece.source.state.doubtful", 6))
        XCTAssertEqual(notes.state(of: notes.sources[1]), notes.text["polkaPiece.source.state.none"])
    }

    /// SP-06: in a third of the screen «Ещё» begins with the open source and its notes, then the others; what is on the screen is by
    /// the notes' own origin, never the source they stand beside.
    func testTheFirstRowsOfMoreAreTheOpenSourceItsNotesAndTheOthers() throws {
        typealias Row = PolkaSourceNow.Row
        let file = materials(), words = file.text
        file.take(layers([original("a")]))
        XCTAssertEqual(file.nowRows, [Row.notes(file.sources[0]), .original(file.sources[1])], "notes alone have no other side")
        file.choose(file.sources[1])
        XCTAssertEqual(file.nowRows, [Row.original(file.sources[1]), .notes(file.sources[1]), .notes(file.sources[0])])
        XCTAssertEqual(file.nowName(ofNotesOf: file.sources[1]), words["polkaPiece.source.recognise"])
        XCTAssertEqual(file.nowName(ofNotesOf: file.sources[0]), words["polkaPiece.materials.notes.file"])

        let paper = materials(own: try summary(originals: [OriginalEntry.documentId: "pdf"]))
        paper.take(layers([pdf]))
        XCTAssertEqual(paper.nowRows, [Row.original(paper.sources[0]), .notes(paper.sources[0])])
        XCTAssertEqual(paper.nowName(ofNotesOf: paper.sources[0]), words["polkaPiece.materials.notes.file"], "a file's notes beside a PDF")
        paper.take(layers([pdf], from: "pdfRecognition", of: OriginalEntry.documentId))
        XCTAssertEqual(paper.nowName(ofNotesOf: paper.sources[0]), words["polkaPiece.materials.notes.scan"])
    }

    /// PD-09, E-toprow-15: half the screen holds the pair while the title keeps room beside it, a third never does.
    func testTheTopBarHoldsThePairWhileTheTitleHasRoom() {
        typealias Bar = PolkaPieceTopBar<EmptyView>
        let controls = 4 * PolkaSize.control
        XCTAssertTrue(Bar.holdsPair(164, in: 590, controls: controls), "«PDF», the arrow, «Ноты» in half an 11″ screen")
        XCTAssertTrue(Bar.holdsPair(237, in: 590, controls: controls), "«Запись», the arrow, «Распознать»")
        XCTAssertTrue(Bar.holdsPair(164, in: 535, controls: controls), "half of the smallest iPad")
        XCTAssertFalse(Bar.holdsPair(300, in: 590, controls: controls), "large text")
        XCTAssertFalse(Bar.holdsPair(100, in: 375, controls: controls), "a third")
        XCTAssertTrue(Bar.holdsPair(400, in: 744, controls: controls), "a whole iPad mini")
        XCTAssertTrue(Bar.holdsPair(164, in: 590, controls: controls, plate: 140), "«Ноты спрятаны» under the title")
        XCTAssertFalse(Bar.holdsPair(164, in: 590, controls: controls + PolkaSize.control, plate: 140), "the plate is not cut for the pair")
    }

    /// E-toprow-18: a third of an 11″ screen has «Закладки», but not while the state's plate needs the room.
    func testAThirdOfTheScreenGivesTheRoomOfBookmarksToTheCapsule() {
        typealias Bar = PolkaPieceTopBar<EmptyView>
        XCTAssertTrue(Bar.holdsBookmarks(in: 375, beside: false))
        XCTAssertFalse(Bar.holdsBookmarks(in: 375, beside: true))
        XCTAssertFalse(Bar.holdsBookmarks(in: 320, beside: false))
        XCTAssertTrue(Bar.holdsBookmarks(in: 535, beside: true))
    }

    /// E-recscreen-24: a recording shown over the notes stops their sound, one sound at a time, and covers their page
    /// (`ScoreController.covered`); the notes shown again are uncovered, and nothing sounds by itself.
    func testARecordingOverTheNotesStopsTheirSoundAndCoversTheirPage() async throws {
        let example = try XCTUnwrap(KitPiece.example)
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        let session = PolkaPieceSession(piece: piece)
        defer {
            session.player.shutdown()
            _ = MusicCore.close(piece: piece.id)
        }
        await session.player.load(piece: piece.id)
        XCTAssertTrue(session.player.ready, "the notes' sound loaded")
        session.play()
        await until { session.player.state == .playing }
        XCTAssertEqual(session.player.state, .playing)

        session.coverNotes(.recording)
        await until { session.player.state == .stopped }
        XCTAssertEqual(session.player.state, .stopped, "one sound at a time")
        XCTAssertTrue(session.score.covered)

        session.coverNotes(nil)
        XCTAssertFalse(session.score.covered)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(session.player.state, .stopped, "back on the notes nothing sounds by itself")
    }
}
