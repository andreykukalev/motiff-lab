import XCTest

@testable import MotiffLab

/// «Материалы пьесы» (#1435; brief 4.13.6 to 4.13.8; canvas B-76, B-124): what stands on its cards, what a row says and opens, and what
/// its menus change, over the real music-core and a library of its own.
@MainActor
final class PolkaMaterialsTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    private var library: LibraryModel!
    private var opened: Set<Int32> = []

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("materials-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaMaterialsTests"))
        defaults.removePersistentDomain(forName: "PolkaMaterialsTests")
        let folder = folder!
        library = LibraryModel(language: "en", folder: { folder }, defaults: defaults)
    }

    override func tearDown() async throws {
        for id in opened { _ = await MusicCore.run { MusicCore.close(piece: id) } }
        opened = []
        library = nil
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: "PolkaMaterialsTests")
    }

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
        let example = try XCTUnwrap(OpenPiece.example)
        let picked = folder.appendingPathComponent("picked-" + example.fileName)
        try example.data.write(to: picked)
        await library.open(.success(picked))
        let piece = try XCTUnwrap(library.piece)
        opened.insert(piece.id)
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

    /// A PDF to a piece of notes alone: the piece opens again with it, and says so.
    func testAPdfAddedOpensThePieceAgainWithIt() async throws {
        let (materials, keeper, reopening) = try await piece()
        XCTAssertEqual(materials.waysToAdd, [.pdf, .recording, .video])
        let bad = folder.appendingPathComponent("Broken.pdf")
        try Data("%PDF broken".utf8).write(to: bad)
        await keeper.picked(bad, as: .pdf)
        XCTAssertEqual(library.piece?.id, materials.piece.id)
        XCTAssertEqual(keeper.told?.text, UIText.of("en")["polkaLibrary.pdfNotAdded.damaged"])
        let pdf = folder.appendingPathComponent("Edition.pdf")
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842)).pdfData { for _ in 1...2 { $0.beginPage() } }.write(to: pdf)
        await keeper.picked(pdf, as: .pdf)
        let again = try XCTUnwrap(library.piece)
        opened.insert(again.id)
        XCTAssertNotEqual(again.id, materials.piece.id)
        guard case .again(nil, let told)? = reopening.landing(of: again) else { return XCTFail("nothing told") }
        XCTAssertTrue(told.text.contains("Edition.pdf"))
        let now = PolkaPieceMaterials(piece: again)
        await now.read()
        XCTAssertEqual(now.sources.map(\.kind), [.pdf, .recording])
        XCTAssertEqual(now.waysToAdd, [.recording, .video])
    }
}
