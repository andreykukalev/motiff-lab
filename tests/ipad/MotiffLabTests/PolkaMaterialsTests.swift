import XCTest

@testable import MotiffLab

/// «Материалы пьесы» (#1435; brief 4.13.6 to 4.13.8; canvas B-76, B-124): what stands on its cards, what a row says and opens, and what
/// its menus change, over the real music-core and a library of its own.
@MainActor
final class PolkaMaterialsTests: OwnLibraryTestCase {
    // MARK: - The cards

    private func original(_ id: String, _ kind: String, state: String = "here", hidden: Bool = false, notes: [String] = []) -> SourceLayers.Original {
        SourceLayers.Original(id: id, kind: kind, shown: "The \(id)", fileName: "\(id).\(kind)", state: state, removedAt: nil, kept: "device",
                              pages: kind == "pdf" ? 5 : nil, durationMs: kind == "audio" ? 182_000 : nil, hidden: hidden, notes: notes, pageMarks: 0)
    }

    private func notes(_ id: String, _ role: String, _ op: String, of original: String? = nil, state: String? = nil, name: String? = nil, hidden: Bool = false) -> SourceLayers.Notes {
        SourceLayers.Notes(id: id, role: role, name: name, op: op, engine: nil, at: nil, original: original, state: state, edits: 0, taken: 0, hidden: hidden)
    }

    private func layers(_ originals: [SourceLayers.Original], _ notes: [SourceLayers.Notes]) -> SourceLayers {
        var layers = SourceLayers()
        (layers.originals, layers.notes) = (originals, notes)
        layers.working = notes.first(where: \.isWorking)?.id
        return layers
    }

    /// An original stands over its notes, the main notes' card first; notes of a file or of an original that is gone stand alone.
    func testTheCardsAreTheOriginalsWithTheirNotesAndTheNotesThatStandAlone() {
        let pdf = OriginalEntry.documentId, file = OriginalEntry.sourceFileId
        let cards = PolkaMaterialCard.all(layers(
            [original(pdf, "pdf", notes: ["n2"]), original(file, "musicxml", notes: ["n1"]), original("a", "audio", notes: ["n3", "n4"]),
             original("gone", "audio", state: "removed", notes: ["n5"]), original("lone", "audio")],
            [notes("n1", "working", "import", of: file), notes("n2", "other", "pdfRecognition", of: pdf), notes("n3", "other", "audioRecognition", of: "a"),
             notes("n4", "version", "import", of: "a"), notes("n5", "other", "audioRecognition", of: "gone", state: "removed"), notes("n6", "other", "import")]))
        XCTAssertEqual(cards.map { $0.original?.id }, [nil, pdf, "a", "lone", nil, nil])
        XCTAssertEqual(cards.map { $0.notes.map(\.id) }, [["n1"], ["n2"], ["n3"], [], ["n5"], ["n6"]], "an old comparison is not shown")
        XCTAssertEqual(Set(cards.map(\.id)).count, cards.count)
    }

    func testARowSaysWhereItsFileIsAndWhetherItIsOnTheScreen() {
        let materials = PolkaPieceMaterials(piece: OpenPiece(id: 9_000_020, title: "Rows", pages: [], timemap: ""))
        let text = materials.text
        let (take, away) = (original("a", "audio", hidden: true, notes: ["n2"]), original("b", "audio", state: "onAnotherDevice"))
        let (main, other) = (notes("n1", "working", "import"), notes("n2", "other", "audioRecognition", of: "a", state: "here", name: "By ear"))
        materials.take(layers([take, away], [main, other]))
        materials.doubtful = { 6 }
        XCTAssertEqual(materials.line(of: take), "3:02 · \(text["polkaMaterials.place.here"]) · \(text["polkaMaterials.hidden"])")
        XCTAssertEqual(materials.line(of: away), "3:02 · \(text["polkaMaterials.place.away"])")
        XCTAssertEqual(materials.line(of: main), "\(text["polkaMaterials.open"]) · \(text.count("polkaMaterials.doubtful", 6))")
        XCTAssertNil(materials.line(of: other))
        XCTAssertEqual([main, other].map(materials.name(of:)), [text["polkaPiece.materials.notes.file"], "By ear"])
        XCTAssertNil(materials.source(of: take), "out of the list, it opens nothing")
        XCTAssertEqual(materials.source(of: away)?.id, "b")
        XCTAssertEqual(materials.source(of: main)?.main, true)
        XCTAssertEqual(materials.source(of: other)?.others, other, "its recording is out of the list, not they")
    }

    /// Notes out of the list are in the panel alone, and what was on the screen and is a source no longer gives way to the main notes.
    func testWhatLeavesTheListLeavesTheScreen() {
        let materials = PolkaPieceMaterials(piece: OpenPiece(id: 9_000_021, title: "Leaves", pages: [], timemap: ""))
        let main = notes("n1", "working", "import")
        materials.take(layers([original("a", "audio")], [main, notes("n2", "other", "import", hidden: true)]))
        XCTAssertEqual(materials.sources.map(\.id), [PolkaPieceSource.notesId, "a"])
        materials.show(recording: "a")
        materials.take(layers([original("a", "audio")], [main]))
        XCTAssertEqual(materials.on, .recording("a"))
        materials.take(layers([original("a", "audio", state: "removed")], [main]))
        XCTAssertEqual(materials.on, .notes)
    }

    // MARK: - What the menus change

    /// Für Elise with a recording beside its notes, in the library, with what keeps its materials.
    private func piece() async throws -> (materials: PolkaPieceMaterials, keeper: PolkaMaterialsKeeper, reopening: PolkaPieceReopening) {
        let piece = try await example()
        let sources = SourcesController()
        await sources.load(piece: piece.id, file: piece.file)
        let project = try XCTUnwrap(sources.projectId)
        addTeardownBlock { try? FileManager.default.removeItem(at: OriginalSounds.folder(project: project)) }
        let take = folder.appendingPathComponent("take.wav")
        try Data([0, 1, 2, 3, 4, 5, 6, 7]).write(to: take)
        await sources.addRecording(take)
        let materials = PolkaPieceMaterials(piece: piece)
        await materials.read()
        let reopening = PolkaPieceReopening(library: library)
        return (materials, PolkaMaterialsKeeper(library: library, mainNotes: PolkaMainNotes(reopening: reopening)), reopening)
    }

    func testARecordingIsNamedAndTakenOutOfTheListAndBack() async throws {
        let (materials, keeper, _) = try await piece()
        let take = try XCTUnwrap(materials.layers.originals.first(where: \.isRecording))
        await keeper.rename(take.id, "Slow one", in: materials)
        XCTAssertEqual(materials.source(of: take)?.name, "Slow one")
        await keeper.rename(take.id, " ", in: materials)
        XCTAssertEqual(materials.source(of: take)?.name, "take.wav")
        keeper.list(take.id, false, in: materials)
        await until(10) { materials.source(of: take) == nil }
        XCTAssertNil(materials.source(of: take))
        XCTAssertTrue(PolkaMaterialCard.all(materials.layers).contains { $0.id == take.id }, "still among the materials")
        XCTAssertNil(keeper.told)
    }

    /// #1156: the notes heard in the whole recording stand beside the main ones, and where nothing was heard that is told.
    func testTheNotesHeardInARecordingAreKeptBesideTheMainOnes() async throws {
        let (materials, _, reopening) = try await piece()
        let take = try XCTUnwrap(materials.layers.originals.first(where: \.isRecording)), main = materials.layers.working
        var answer = RecordingReading.Heard.failure(RecordingProblem("No network"))
        let heard = PolkaHeardNotes(reopening: reopening, reading: RecordingReading { _, _, _, _, _ in answer })
        var told: [PolkaSessionNotice] = []
        heard.tell = { told.append($0) }
        await heard.read(take.id, FrameChoice(), Account(options: nil), of: materials.piece, materials.text) { false }
        XCTAssertEqual(told.map(\.detail), ["No network"])
        let notes = (0..<16).map { (index: Int) -> HeardMidi.Note in (key: UInt8(60 + index % 5), from: index * 500, to: index * 500 + 450) }
        answer = .success(HeardMidi.recording(notes, milliseconds: 8_000))
        await heard.read(take.id, FrameChoice(), Account(options: nil), of: materials.piece, materials.text) { false }
        await materials.read()
        XCTAssertEqual(told.count, 2)
        XCTAssertEqual(materials.layers.working, main, "the main notes stay")
        XCTAssertEqual(materials.source(of: take)?.others?.original, take.id)
    }

    /// #1156: two stretches of one recording opened as notes have notes of their own, and each opened again adds none (E-rechear-11).
    func testEachStretchOpensItsOwnNotes() async throws {
        let (materials, keeper, _) = try await piece()
        let take = try XCTUnwrap(materials.layers.originals.first(where: \.isRecording))
        let session = PolkaRecordingSession(piece: materials.piece, original: take.id)
        let store = RecordingReads(root: folder.appendingPathComponent("Reads")), recognition = PolkaRecordingRecognition(stretches: PolkaStretchReadings(store: store))
        recognition.take(session, materials)
        func open(_ start: Int, _ key: UInt8) async throws -> String {
            let notes: [HeardMidi.Note] = [(key: 40, from: 0, to: 1_900), (key: key, from: 0, to: 900), (key: key + 3, from: 1_000, to: 1_900)]
            let read = store.reads(of: take.id, in: try XCTUnwrap(materials.piece.own?.id)).first { $0.start == start }
                ?? RecordingRead(start..<(start + 2_000), heard: HeardMidi.recording(notes, milliseconds: 2_000).request, entered: [:], key: nil)
            materials.show(recording: take.id)
            await recognition.open(read)
            await recognition.openAsNotes(keeper)
            return try XCTUnwrap(recognition.shown?.read.notes)
        }
        let first = try await open(0, 64), second = try await open(4_000, 67), count = materials.layers.notes.count
        XCTAssertNotEqual(first, second)
        let again = try await open(0, 64)
        XCTAssertEqual(again, first)
        XCTAssertEqual(materials.layers.notes.count, count, "nothing is added again")
        recognition.leave()
    }

    /// #1156: a piece under the library stays there as its recording's first notes come, and opens anew once asked for (E-rechear-8).
    func testAPieceUnderTheLibraryIsOutgrownInPlace() async throws {
        let (materials, _, reopening) = try await piece()
        PieceFileKeeper.shared.keep(materials.piece)
        XCTAssertTrue(PieceFileKeeper.shared.isOwn(materials.piece.id))
        await reopening.outgrow(materials.piece)
        XCTAssertFalse(PieceFileKeeper.shared.isOwn(materials.piece.id))
        XCTAssertEqual(library.piece?.id, materials.piece.id, "nothing comes to the screen by itself")
    }

    func testARemovedRecordingComesBackFromItsNotice() async throws {
        let (materials, keeper, _) = try await piece()
        let take = try XCTUnwrap(materials.layers.originals.first(where: \.isRecording))
        materials.show(recording: take.id)
        await keeper.remove(take, from: materials)
        XCTAssertEqual(materials.on, .notes)
        XCTAssertFalse(PolkaMaterialCard.all(materials.layers).contains { $0.id == take.id })
        XCTAssertEqual(keeper.told?.offer, .bringMaterialBack)
        keeper.bringBack()
        await until(10) { materials.source(of: take) != nil }
        XCTAssertEqual(materials.source(of: take)?.here, true, "its sound was kept")
        keeper.bringBack()
        XCTAssertNil(keeper.told?.offer, "once")
    }

    /// A PDF of two pages added; the piece as it opened again.
    private func addEdition(_ keeper: PolkaMaterialsKeeper) async throws -> OpenPiece {
        let pdf = folder.appendingPathComponent("Edition.pdf")
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { for _ in 1...2 { $0.beginPage() } }.write(to: pdf)
        await keeper.picked(pdf, as: .pdf)
        return try nowOpen()
    }

    private func nowOpen() throws -> OpenPiece {
        let piece = try XCTUnwrap(library.piece)
        opened.insert(piece.id)
        return piece
    }

    private func told(_ reopening: PolkaPieceReopening, _ piece: OpenPiece) -> PolkaSessionNotice? {
        if case .again(_, let told)? = reopening.landing(of: piece) { told } else { nil }
    }

    /// A PDF to a piece of notes alone: the piece opens again with it, and says so.
    func testAPdfAddedOpensThePieceAgainWithIt() async throws {
        let (materials, keeper, reopening) = try await piece()
        XCTAssertEqual(materials.waysToAdd, [.pdf, .recording, .video])
        let bad = folder.appendingPathComponent("Broken.pdf")
        try Data("%PDF broken".utf8).write(to: bad)
        await keeper.picked(bad, as: .pdf)
        XCTAssertEqual(library.piece?.id, materials.piece.id)
        XCTAssertEqual(keeper.told?.text, UIText.of("en")["polkaLibrary.pdfNotAdded.damaged"])
        let again = try await addEdition(keeper)
        XCTAssertNotEqual(again.id, materials.piece.id)
        guard case .again(nil, let told)? = reopening.landing(of: again) else { return XCTFail("nothing told") }
        XCTAssertTrue(told.text.contains("Edition.pdf"))
        let now = PolkaPieceMaterials(piece: again)
        await now.read()
        XCTAssertEqual(now.sources.map(\.kind), [.pdf, .recording])
        XCTAssertEqual(now.waysToAdd, [.recording, .video])
    }

    // MARK: - The notes removed, their PDF kept (IN-17)

    func testTheMainNotesAreRemovedOnlyBesideAPdfAndComeBack() async throws {
        let (alone, keeper, reopening) = try await piece()
        let text = UIText.of("en")
        let imported = try XCTUnwrap(alone.layers.notes.first(where: \.isWorking))
        XCTAssertFalse(alone.mayRemove(imported), "nothing would be left of the piece")
        KitPiece.markPhrases(of: alone.piece.id)
        let both = PolkaPieceMaterials(piece: try await addEdition(keeper))
        await both.read()
        let main = try XCTUnwrap(both.layers.notes.first(where: \.isWorking))
        XCTAssertTrue(both.mayRemove(main))
        keeper.ask(.removeNotes(main), of: both)
        await until(10) { keeper.asking != nil }
        let removing = try XCTUnwrap(keeper.asking?.removing)
        XCTAssertEqual(removing.stays.pages, 2)
        XCTAssertGreaterThan(removing.stays.phrases, 0)
        XCTAssertEqual(removing.stays.recordings, 1)
        keeper.close()

        await keeper.remove(main, from: both)
        let left = try nowOpen()
        XCTAssertTrue(left.isDocument)
        XCTAssertEqual(told(reopening, left)?.text, text["polkaMaterials.notes.removed"])
        XCTAssertEqual(told(reopening, left)?.offer, .bringMaterialBack)
        let materials = PolkaPieceMaterials(piece: left)
        await materials.read()
        XCTAssertEqual(materials.sources.map(\.kind), [.pdf, .recording], "no notes to choose")
        XCTAssertEqual(materials.layers.removedNotes.map(\.id), [main.id])

        keeper.bringBack()
        await until(20) { self.library.piece?.isDocument == false }
        let back = try nowOpen()
        XCTAssertFalse(back.isDocument)
        XCTAssertEqual(told(reopening, back)?.text, text["polkaMaterials.notes.back"])
        let shelf = await MusicCore.run { MusicCore.call(piece: back.id, "phrases", "{}") }
        XCTAssertEqual(PiecePhrases(answer: shelf)?.units.count, 3, "the phrases waited")
    }

    /// The PDF's pages of `piece` open for writing.
    private func pages(of piece: OpenPiece) async -> PdfStylus {
        let pdf = PdfController()
        await pdf.load(piece: piece.id, beside: !piece.isDocument, text: UIText.of("en"))
        let stylus = PdfStylus(pdf, of: piece)
        PieceFileKeeper.shared.keep(piece, with: stylus)
        stylus.away = false
        await stylus.keepLast()
        addTeardownBlock { @MainActor in _ = (pdf, stylus) }
        return stylus
    }

    /// A stroke on the first page, kept with its step.
    private func write(_ id: String, on piece: OpenPiece, _ stylus: PdfStylus) async throws {
        let stroke = try XCTUnwrap(DocumentStroke(id: id, tool: "pen", colour: "graphite", size: 0.16, page: 1, box: CGRect(x: 0, y: 0, width: 595, height: 842),
                                                  points: [(CGPoint(x: 10, y: 10), 0.5), (CGPoint(x: 90, y: 10), 0.5)]))
        let request = facadeRequest(["strokes": [stroke.fields]])
        _ = await MusicCore.run { PieceCore(piece: piece.id).send(.documentInkAdd, request) }
        stylus.writes.steps.record(InkStep(added: [id], strokes: [stroke.fields]))
    }

    /// Für Elise with a PDF beside it, its main notes, and what keeps its materials; the pen's steps are forgotten after the test.
    private func besidePdf() async throws -> (materials: PolkaPieceMaterials, main: SourceLayers.Notes, keeper: PolkaMaterialsKeeper, reopening: PolkaPieceReopening) {
        let (_, keeper, reopening) = try await piece()
        let both = PolkaPieceMaterials(piece: try await addEdition(keeper))
        await both.read()
        addTeardownBlock { InkJournal.forget() }
        return (both, try XCTUnwrap(both.layers.notes.first(where: \.isWorking)), keeper, reopening)
    }

    /// #1496: the drawings on the PDF's pages and the steps to take them back outlive the notes removed and brought back, and so do the
    /// steps in those notes.
    func testThePenGoesOnAsTheNotesAreRemovedAndComeBack() async throws {
        let (both, main, keeper, _) = try await besidePdf()
        let own = try XCTUnwrap(both.piece.own?.id), inNotes = InkJournal(piece: own)
        _ = await inNotes.open(with: [])
        inNotes.add(.step(InkStep(added: ["n"], strokes: [["id": "n", "bar": 0]])))
        let first = await pages(of: both.piece)
        try await write("s1", on: both.piece, first)
        await keeper.remove(main, from: both)
        await first.leave()

        let left = try nowOpen(), second = await pages(of: left)
        XCTAssertTrue(second.canGoBack, "the step before the notes went")
        try await write("s2", on: left, second)
        keeper.bringBack()
        await until(20) { self.library.piece?.isDocument == false }
        await second.leave()

        let back = try nowOpen(), third = await pages(of: back)
        let strokes = await third.writes.strokes(on: 1...1)
        XCTAssertEqual(strokes.map(\.id), ["s1", "s2"])
        XCTAssertEqual(third.writes.steps.last?.added, ["s2"])
        third.writes.steps.takeBack()
        XCTAssertEqual(third.writes.steps.last?.added, ["s1"])
        let steps = await InkJournal(piece: own).open(with: ["n"])
        XCTAssertEqual(steps.done.map(\.added), [["n"]])
    }

    /// The notes read from the PDF show just as those removed before are brought back: one opens after the other, and the piece stays.
    func testTwoOpeningsAtOnceLeaveThePieceOnTheScreenWithItsNotes() async throws {
        let (both, main, keeper, reopening) = try await besidePdf()
        await keeper.remove(main, from: both)
        let left = try nowOpen()
        reopening.show(left)
        keeper.bringBack()
        await until(20) { self.library.piece.map { !$0.isDocument } ?? true }
        let back = try nowOpen()
        XCTAssertFalse(back.isDocument)
        XCTAssertEqual(told(reopening, back)?.text, UIText.of("en")["polkaMaterials.notes.back"])
        let gone = await reopening.inTurn(OpenPiece(id: 9_000_022, title: "Another", pages: [], timemap: "")) { _ in true }
        XCTAssertFalse(gone, "a piece left is not changed")
    }

    /// Only what the piece has is named; with other notes than the main ones, those stay.
    func testTheQuestionNamesWhatStaysAndWhatGoes() {
        let text = UIText.of("en")
        let all = NotesRemovingAnswer(stays: .init(pages: 5, pageMarks: 2, phrases: 4, recordings: 1),
                                      goes: .init(fingers: 14, marginNotes: 3, drawn: 1, corrections: 2, drafts: ["Ending"]))
        XCTAssertEqual(PolkaRemoveNotesDialog.stays(all.stays, main: false, photos: false, text),
                       ["PDF, 5 pages", text["polkaMaterials.notes.stays.drawn"], text["polkaMaterials.notes.stays.phrases"], "1 recording"])
        XCTAssertEqual(PolkaRemoveNotesDialog.goes(all.goes, text),
                       [text["polkaMaterials.notes.goes.notes"], "14 finger numbers and 3 remarks in the notes", text["polkaMaterials.notes.goes.drawn"], "2 corrected notes",
                        "the draft “Ending”"])
        let bare = NotesRemovingAnswer(stays: .init(pages: nil, pageMarks: 0, phrases: 0, recordings: 0),
                                       goes: .init(fingers: 1, marginNotes: 0, drawn: 0, corrections: 0, drafts: []))
        XCTAssertEqual(PolkaRemoveNotesDialog.stays(bare.stays, main: true, photos: false, text), [text["polkaMaterials.notes.stays.main"]])
        XCTAssertEqual(PolkaRemoveNotesDialog.goes(bare.goes, text), [text["polkaMaterials.notes.goes.notes"], "1 finger number"])
    }

    func testWhatFollowedIsToldWithTheOtherNumberOfBars() {
        let text = UIText.of("en")
        XCTAssertNil(PolkaNotesFollowed.words(["otherBars": NSNull(), "followed": NSNull()], text))
        XCTAssertEqual(PolkaNotesFollowed.words(["otherBars": ["before": 46, "now": 48], "followed": ["text": "carried over: 2 phrases"]], text),
                       text.format("polkaPiece.source.otherBars", "48", "46") + ". Carried over: 2 phrases")
    }
}
