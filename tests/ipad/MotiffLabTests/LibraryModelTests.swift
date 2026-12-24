import XCTest
@testable import MotiffLab

/// The library's model (W2.12, v1.6 i-11b): the shelf made from the project files of its folder, the tab kept on the
/// device with the order it starts, and the one owner of opening, switching and deleting a piece.
@MainActor
final class LibraryModelTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    /// The pieces opened in music-core here, closed again at the end.
    private var opened: [Int32] = []

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "LibraryModelTests"))
        defaults.removePersistentDomain(forName: "LibraryModelTests")
    }

    override func tearDown() async throws {
        for piece in opened { _ = await MusicCore.run { MusicCore.close(piece: piece) } }
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: "LibraryModelTests")
    }

    /// What the library's recognition was told is on screen, in order.
    private var onScreen: [URL?] = []

    private func model(remove: @escaping (URL) throws -> Void = { try FileManager.default.removeItem(at: $0) }) -> LibraryModel {
        let folder = folder!
        return LibraryModel(language: "en", folder: { folder }, defaults: defaults, remove: remove) { [weak self] file in
            self?.onScreen.append(file)
        }
    }

    /// The kit's Für Elise as a file picked in Files, outside the library's folder.
    private func pickedFile() throws -> URL {
        let example = try XCTUnwrap(KitPiece.example)
        let picked = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(example.fileName)")
        try example.data.write(to: picked)
        addTeardownBlock { try? FileManager.default.removeItem(at: picked) }
        return picked
    }

    func testAnotherTabStartsFromAForgetsThePlaylistAndIsKeptOnTheDevice() {
        let library = model()
        XCTAssertEqual(library.tab, .all, "nothing kept yet")
        library.query = library.query.sorted(by: .composer).sorted(by: .composer)
        XCTAssertFalse(library.query.ascending)

        library.tab = .playlists
        XCTAssertEqual(library.query.sort, .title, "each tab starts from A")
        XCTAssertTrue(library.query.ascending)
        XCTAssertEqual(defaults.string(forKey: LibraryModel.tabKey), "playlists")
        XCTAssertEqual(model().tab, .playlists, "the tab shown last comes back")
        library.picked = LibraryGroup(name: "Recital", count: 2, playlist: "list_r")
        XCTAssertEqual(library.query.sort, .own, "a playlist opens in its own order")
        library.tab = .playlists
        XCTAssertEqual(library.picked?.playlist, "list_r", "the same tab again changes nothing")
        library.tab = .all
        XCTAssertNil(library.picked, "the playlist picked belongs to the tab before")

        defaults.set("composers", forKey: LibraryModel.tabKey)
        XCTAssertEqual(model().tab, .all, "a tab of an earlier build comes back as the pieces")
    }

    func testAPieceFromFilesBecomesAProjectFileOnTheShelfAndIsDeletedFromIt() async throws {
        let library = model()
        await library.open(.success(try pickedFile()))
        let piece = try XCTUnwrap(library.piece, library.failure.map { "\($0)" } ?? "not opened")
        opened.append(piece.id)
        let file = try XCTUnwrap(piece.file)
        XCTAssertEqual(ProjectFiles.list(in: folder).map(\.url.lastPathComponent), ["Für Elise.motiff.json"], "saved in the library's folder, named by the work's title (ADD-03)")
        XCTAssertEqual(file.lastPathComponent, "Für Elise.motiff.json")
        XCTAssertEqual(library.entries.map(\.title), ["Für Elise"])
        XCTAssertFalse(library.opening)

        // Only the screen shown asks for its other view.
        let other = OpenPiece(id: piece.id + 1000, title: "", pages: [], timemap: "")
        await library.switchView(from: other, to: .kept)
        XCTAssertEqual(library.piece?.id, piece.id, "a screen no longer shown switches nothing")

        library.piece = nil
        let shown = try XCTUnwrap(library.entries.first?.url)
        await library.delete(shown)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        XCTAssertTrue(library.entries.isEmpty)
        XCTAssertTrue(library.projects.isEmpty)
        XCTAssertTrue(library.summaries.isEmpty)
    }

    /// «Удалить пьесу» of the piece on the screen (`PolkaLibraryRoot.deleteOpen`): the piece is discarded first, its
    /// screen is told only once its file has gone and its copy online is marked to go, and the save its screen makes as
    /// it leaves writes no file back; a piece kept after all is saved again.
    func testAnOpenPieceDeletedIsToldGoneAfterItsFileAndIsNotWrittenBack() async throws {
        let library = model()
        await library.open(.success(try pickedFile()))
        let piece = try XCTUnwrap(library.piece, library.failure.map { "\($0)" } ?? "not opened")
        opened.append(piece.id)
        let file = try XCTUnwrap(piece.file)
        let id = try XCTUnwrap(library.summaries[file]?.id)
        let account = Account(options: nil, defaults: defaults)
        // The mark is written to the environment's own records: they are put back as they were.
        let records = account.environment.syncRecordsURL
        let before = try? Data(contentsOf: records)
        addTeardownBlock {
            if let before { try? before.write(to: records) } else { try? FileManager.default.removeItem(at: records) }
        }

        PieceFileKeeper.discard(piece: piece.id)
        let told = expectation(description: "the screen told")
        LibrarySync(copyTitle: { _ in "" }).deleteHereAndOnline([file], account, library, syncOn: false) {
            XCTAssertFalse(FileManager.default.fileExists(atPath: file.path), "the file has gone")
            XCTAssertNil(library.summaries[file], "and its line")
            XCTAssertEqual(SyncRecords.load(from: records)[id]?.deletedHere, true, "its copy online is marked to go")
            told.fulfill()
        }
        await fulfillment(of: [told], timeout: 10)
        try await ProjectFiles.save(piece: piece.id, to: file)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path), "a discarded piece's save writes no file back")

        PieceFileKeeper.takeBack(piece: piece.id)
        try await ProjectFiles.save(piece: piece.id, to: file)
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path), "a piece kept after all is saved again")
    }

    /// The app opens on the piece left last (spec library-on-call §1 and §3): the piece opened goes first among those opened
    /// last, Back to the library keeps it, the next launch opens it again, the piece open is not among «Продолжить», and a
    /// deleted piece, or one whose file has gone otherwise, leaves the list.
    func testThePieceOpenedLastOpensAgainAndADeletedOneLeavesTheList() async throws {
        let library = model()
        await library.open(.success(try pickedFile()))
        let piece = try XCTUnwrap(library.piece, library.failure.map { "\($0)" } ?? "not opened")
        opened.append(piece.id)
        let name = try XCTUnwrap(piece.file?.lastPathComponent)
        XCTAssertEqual(library.recent.map(\.file), [name])
        XCTAssertEqual(library.recent.first?.pdf, false, "shown as its notes")
        XCTAssertTrue(library.continuing.isEmpty, "the piece open is not a card")
        library.piece = nil
        XCTAssertEqual(library.lastPiece?.file, name, "Back to the library keeps it")
        XCTAssertEqual(library.continuing.map(\.entry.url.lastPathComponent), [name])

        let next = model()
        await next.reload()
        XCTAssertEqual(next.lastPiece?.file, name, "kept on the device for the next launch")
        let reopened = await next.reopenLast()
        if let again = next.piece { opened.append(again.id) }
        XCTAssertTrue(reopened, next.failure.map { "\($0)" } ?? "not opened")
        XCTAssertEqual(next.piece?.file?.lastPathComponent, name)
        next.piece = nil

        let file = folder.appendingPathComponent(name)
        await next.delete(file)
        XCTAssertTrue(next.recent.isEmpty, "a deleted piece leaves the list")
        XCTAssertNil(next.lastPiece)
        let none = await next.reopenLast()
        XCTAssertFalse(none, "nothing to open: the library shows")
        try Data("{}".utf8).write(to: folder.appendingPathComponent("Other.motiff.json"))
        await library.reload()
        XCTAssertTrue(library.recent.isEmpty, "a file gone leaves the list as the library reads its folder")
    }

    /// E-library-7: the library read before the file of the piece just left is written, or never written at all (the app
    /// closed over it), says the piece was opened now, not when its file was last saved, and puts it first by date.
    func testAPieceJustOpenedIsTheLastOpenedWhateverItsFileSays() async throws {
        let library = model()
        await library.open(.success(try pickedFile()))
        let piece = try XCTUnwrap(library.piece, library.failure.map { "\($0)" } ?? "not opened")
        opened.append(piece.id)
        let file = try XCTUnwrap(piece.file)
        let longAgo = Date(timeIntervalSince1970: 1_700_000_000)
        try await ProjectFiles.save(piece: piece.id, to: file, now: longAgo)
        let other = folder.appendingPathComponent("Other.motiff.json")
        try await ProjectFiles.save(piece: piece.id, to: other, now: longAgo.addingTimeInterval(86_400))
        library.piece = nil
        await library.reload()
        let read = await PieceSummary.read(try Data(contentsOf: file))
        XCTAssertEqual(read?.opened, longAgo, "the file does not know of it yet")
        let byDate = LibraryShelf.apply(library.entries, LibraryQuery(sort: .recent), locale: Locale(identifier: "en"))
        XCTAssertEqual(byDate.map(\.url.lastPathComponent), [file.lastPathComponent, other.lastPathComponent], "by its file it would be the last")
        XCTAssertEqual(byDate.first?.modified, library.recent.first?.opened)
    }

    func testAFailedDownloadSaysWhyAndLeavesTheLibraryAsItWas() async {
        let library = model()
        await library.openDownloaded { .failure(.offline) }
        XCTAssertEqual(library.failure, .notDownloaded(.offline))
        XCTAssertFalse(library.opening)
        XCTAssertNil(library.piece)
    }

    /// Robustness (v1.6 i-11b): a project saved online that came but could not be read left the library waiting for good,
    /// its spinner over a screen that took no tap; now it says why and the library answers again.
    func testADownloadedFileThatCannotBeReadSaysWhyAndLeavesTheLibraryUsable() async {
        let library = model()
        let missing = folder.appendingPathComponent("Gone.motiff.json")
        await library.openDownloaded { .success(missing) }
        XCTAssertNotNil(library.failure, "why it did not open")
        XCTAssertFalse(library.opening, "the library answers taps again")
        XCTAssertNil(library.piece)
    }

    /// Robustness (v1.6 i-11b, the UI review's «three guards for one switch»): one opening at a time whatever asks: a
    /// second ask while a piece is being opened (here a file from Files while a copy online downloads) does nothing,
    /// where it opened a second piece over the first.
    func testASecondOpenWhileOneIsUnderWayDoesNothing() async throws {
        let library = model()
        let picked = try pickedFile()
        await library.openDownloaded {
            XCTAssertTrue(library.opening)
            await library.open(.success(picked))
            return .failure(.offline)
        }
        if let piece = library.piece { opened.append(piece.id) }
        XCTAssertNil(library.piece, "nothing opened meanwhile")
        XCTAssertTrue(ProjectFiles.list(in: folder).isEmpty, "and nothing saved")
        XCTAssertFalse(library.opening)
    }

    /// Robustness (v1.6 i-11b): a project file that could not be removed went off the list and came back at the next
    /// reading, as if deleted; now its line stays and the library says why. One already gone is taken off as deleted.
    func testAPieceWhoseFileCannotBeRemovedKeepsItsLineAndSaysWhy() async throws {
        let library = model { _ in throw CocoaError(.fileWriteNoPermission) }
        await library.open(.success(try pickedFile()))
        let piece = try XCTUnwrap(library.piece, library.failure.map { "\($0)" } ?? "not opened")
        opened.append(piece.id)
        library.piece = nil
        let file = try XCTUnwrap(library.entries.first?.url)

        await library.delete(file)
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
        XCTAssertEqual(library.entries.map(\.url), [file], "the piece is still here, and so is its line")
        XCTAssertEqual(library.failure, .deleteFailed(title: "Für Elise"), "why")

        try FileManager.default.removeItem(at: file)
        await library.delete(file)
        XCTAssertTrue(library.entries.isEmpty, "a file gone already is taken off")
    }

    /// E-concert-8, brief 4.2.11: sight-reading ends with its piece, Back to the library or another piece opened in its
    /// place (the collage's «Открыть»); never for the piece's other view (PDF | Notes) or itself opened again.
    func testThePieceLeavesTheScreenForTheLibraryOrAnotherPieceOnly() {
        var left = 0
        let folder = folder!
        let library = LibraryModel(language: "en", folder: { folder }, defaults: defaults, pieceLeft: { left += 1 })
        let notes = folder.appendingPathComponent("Nocturne.motiff.json"), pdf = folder.appendingPathComponent("Nocturne PDF.motiff.json")
        func piece(_ id: Int32, _ file: URL?, other: URL? = nil) -> OpenPiece {
            var piece = OpenPiece(id: id, title: "Nocturne", pages: [], timemap: "")
            piece.file = file
            piece.other = other.map { OtherView(file: $0, pages: PageMap(starts: [])) }
            return piece
        }
        library.piece = piece(1, notes, other: pdf)
        XCTAssertEqual(left, 0, "opened from the library")
        library.piece = piece(2, pdf, other: notes)
        library.piece = piece(3, notes, other: pdf)
        library.piece = piece(4, notes)
        XCTAssertEqual(left, 0, "its other view and itself opened again: the same piece")
        library.piece = piece(5, folder.appendingPathComponent("Prelude.motiff.json"))
        XCTAssertEqual(left, 1, "another piece in its place")
        library.piece = nil
        XCTAssertEqual(left, 2, "Back to the library")
        library.piece = piece(6, notes)
        library.piece = piece(7, nil)
        XCTAssertEqual(left, 3, "a piece without a file (its save failed) is another piece")
        library.piece = piece(8, notes)
        XCTAssertEqual(left, 4, "in the place of one without a file too")
        library.piece = piece(9, nil)
        library.piece = piece(10, nil)
        XCTAssertEqual(left, 6, "two without a file are never the same piece, though their files and other views are both nil")
    }

    /// The library's recognition is told the piece on screen by the model alone, so it never writes the notes under it:
    /// the file opened, nothing once Back leaves it, and the piece still shown when another could not be opened.
    func testTheRecognitionIsToldThePieceOnScreen() async throws {
        let library = model()
        await library.open(.success(try pickedFile()))
        let piece = try XCTUnwrap(library.piece, library.failure.map { "\($0)" } ?? "not opened")
        opened.append(piece.id)
        XCTAssertEqual(onScreen.last, piece.file, "the piece opened")

        await library.openProject(folder.appendingPathComponent("Gone.motiff.json"))
        XCTAssertEqual(onScreen.last, piece.file, "not opened: the piece still on screen")

        library.piece = nil
        XCTAssertEqual(onScreen.last, .some(nil), "Back: none")
    }

    /// «Начать с классики» (v1.17, E-starter-3, E-starter-4): a piece the app carries becomes an ordinary piece of the
    /// library, titled, with its composer and the tag «Классика» in its project file; tapped again it opens that copy, not
    /// a second; deleted, the next tap adds it anew.
    func testAStarterPieceIsAddedOnceWithItsTitleComposerAndTag() async throws {
        let library = model()
        let minuet = try XCTUnwrap(StarterPieces.all.first { $0.id == "petzold-minuet-g" }, "the minuet is in the app")
        await library.openStarter(minuet, tag: "Classical")
        let piece = try XCTUnwrap(library.piece, library.failure.map { "\($0)" } ?? "not opened")
        opened.append(piece.id)
        XCTAssertEqual(piece.title, "Minuet in G major, BWV Anh. 114")
        let file = try XCTUnwrap(piece.file)
        let entry = try XCTUnwrap(library.entries.first)
        XCTAssertEqual(library.entries.count, 1)
        XCTAssertEqual(entry.title, "Minuet in G major, BWV Anh. 114")
        XCTAssertEqual(entry.composer, "Christian Petzold")
        XCTAssertEqual(entry.tags, ["Classical"])
        XCTAssertEqual(library.copy(of: minuet), file, "known as the app's minuet by its original")
        let example = try XCTUnwrap(StarterPieces.example)
        XCTAssertNil(library.copy(of: example), "Für Elise is not here")

        library.piece = nil
        await library.openStarter(minuet, tag: "Classical")
        let again = try XCTUnwrap(library.piece, library.failure.map { "\($0)" } ?? "not opened again")
        opened.append(again.id)
        XCTAssertEqual(again.file, file, "the copy here opens")
        XCTAssertEqual(ProjectFiles.list(in: folder).count, 1, "no second copy")

        library.piece = nil
        await library.delete(file)
        XCTAssertNil(library.copy(of: minuet), "deleted: no copy")
        await library.openStarter(minuet, tag: "Classical")
        let anew = try XCTUnwrap(library.piece, library.failure.map { "\($0)" } ?? "not added anew")
        opened.append(anew.id)
        XCTAssertEqual(ProjectFiles.list(in: folder).count, 1, "added anew")
        XCTAssertEqual(library.copy(of: minuet), anew.file)
    }
}
