import XCTest
@testable import MotiffLab

/// The library's playlists (v1.7 p-4, the score-reading spec section 6) through its model: the playlists file beside the
/// project files (`PlaylistsRecord`), into which the pieces' playlists of earlier builds are moved, each piece once
/// (also one that comes later), every edit the library offers, each through music-core, and a file that is a later
/// build's or cannot be read, shown and never changed (E-playlists-6).
@MainActor
final class LibraryPlaylistsTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "LibraryPlaylistsTests"))
        defaults.removePersistentDomain(forName: "LibraryPlaylistsTests")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: "LibraryPlaylistsTests")
    }

    private func model() -> LibraryModel {
        let folder = folder!
        return LibraryModel(text: UIText(language: "en"), folder: { folder }, defaults: defaults)
    }

    /// A project file of the kit's Für Elise titled `title`, with its id, as a build before 1.7 wrote it: the playlists
    /// in its `metadata` (and the ids it had before, when re-keyed).
    @discardableResult
    private func piece(_ title: String, id: String, on playlists: [String] = [], formerIds: [String] = []) throws -> URL {
        let example = try XCTUnwrap(KitPiece.example)
        let opened = facadeObject(MusicCore.open(fileName: example.fileName, data: example.data, request: #"{"id": "\#(id)"}"#))
        let number = try XCTUnwrap((opened?["piece"] as? NSNumber)?.int32Value)
        defer { MusicCore.close(piece: number) }
        let saved = MusicCore.call(piece: number, "project.save")
        var file = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(saved.utf8)) as? [String: Any])
        var workspace = try XCTUnwrap(file["workspace"] as? [String: Any])
        workspace["metadata"] = ["title": title, "playlists": playlists]
        file["workspace"] = workspace
        if !formerIds.isEmpty { file["formerIds"] = formerIds }
        let url = folder.appendingPathComponent("\(title).motiff.json")
        try JSONSerialization.data(withJSONObject: file).write(to: url)
        return url
    }

    private func names(_ library: LibraryModel) -> [String] {
        library.shelfPlaylists.map(\.name)
    }

    private func pieces(_ library: LibraryModel, _ name: String) -> [String]? {
        library.shelfPlaylists.first { $0.name == name }?.pieces
    }

    func testTheFirstReadingMovesThePiecesPlaylistsInInTheLibrarysOrder() async throws {
        try piece("B minuet", id: "p_b", on: ["Recital"])
        try piece("A waltz", id: "p_a", on: ["Recital", "Exam"])
        let library = model()

        await library.reload()

        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent(PlaylistsRecord.fileName).path))
        XCTAssertEqual(names(library), ["Recital", "Exam"], "in the order a name is first met, from A by title")
        XCTAssertEqual(pieces(library, "Recital"), ["p_a", "p_b"], "in the order the library showed them")
        XCTAssertEqual(library.entries.first { $0.project == "p_a" }?.playlists, ["Recital", "Exam"])
        XCTAssertEqual(library.playlists, ["Exam", "Recital"], "the filter's names, from A")

        // Once a piece: the file is the playlists' from now on, whatever the pieces' files still say.
        _ = await library.deletePlaylist(try XCTUnwrap(library.shelfPlaylists.first { $0.name == "Exam" }?.id))
        _ = await library.removeFromPlaylist(try XCTUnwrap(library.shelfPlaylists.first?.id), [try XCTUnwrap(library.entries.first { $0.project == "p_b" }?.url)])
        await library.reload()
        XCTAssertEqual(names(library), ["Recital"], "not moved in again")
        XCTAssertEqual(pieces(library, "Recital"), ["p_a"], "a piece taken off is not put back")
    }

    /// The lead's decision 23 as review 1 revised it: a piece that comes after the first move still naming playlists (a
    /// copy «Получить здесь» wrote as it came, a file that could not be read at the first move) goes on them, at the end.
    func testAPieceThatComesLaterStillNamingPlaylistsGoesOnThemAtTheEnd() async throws {
        try piece("B minuet", id: "p_b", on: ["Recital"])
        let unreadable = folder.appendingPathComponent("A waltz.motiff.json")
        try Data("not a project file".utf8).write(to: unreadable)
        let library = model()
        await library.reload()
        XCTAssertEqual(pieces(library, "Recital"), ["p_b"])

        try FileManager.default.removeItem(at: unreadable)
        try piece("A waltz", id: "p_a", on: ["recital", "Exam"])
        try piece("C prelude", id: "p_c", on: ["Exam"])
        await library.reload()

        XCTAssertEqual(names(library), ["Recital", "Exam"])
        XCTAssertEqual(pieces(library, "Recital"), ["p_b", "p_a"], "at the end of the playlist of its name, whatever the letter case")
        XCTAssertEqual(pieces(library, "Exam"), ["p_a", "p_c"], "a new one at the end, its pieces in the library's order")
    }

    /// Review 2: a piece moved under one id that comes back under another (a copy merged into it, `formerIds`) still
    /// naming the playlists is not moved again, so one the player took it off does not get it back.
    func testAPieceMovedBeforeUnderAnotherIdIsNotMovedAgain() async throws {
        let old = try piece("A waltz", id: "p_old", on: ["Recital"])
        try piece("B minuet", id: "p_b", on: ["Recital"])
        let library = model()
        await library.reload()
        _ = await library.removeFromPlaylist(try XCTUnwrap(library.shelfPlaylists.first?.id), [old])
        XCTAssertEqual(pieces(library, "Recital"), ["p_b"])

        try FileManager.default.removeItem(at: old)
        try piece("A waltz", id: "p_new", on: ["Recital"], formerIds: ["p_old"])
        await library.reload()

        XCTAssertEqual(pieces(library, "Recital"), ["p_b"], "taken off, not put back under its new id")
        try FileManager.default.removeItem(at: folder.appendingPathComponent("A waltz.motiff.json"))
        try piece("A waltz", id: "p_newer", on: ["Recital"], formerIds: ["p_new"])
        await library.reload()
        XCTAssertEqual(pieces(library, "Recital"), ["p_b"], "its id now counts as moved too")
    }

    func testTheStoreGivesWhatItLastWroteAndReplacesOnlyTheFileItGave() async throws {
        try piece("A waltz", id: "p_a", on: ["Recital"])
        let library = model()
        await library.reload()
        let record = library.playlistsRecord
        let read = await record.current()
        let here = try XCTUnwrap(read)

        let none = await record.replace(nil, with: "{}")
        XCTAssertFalse(none, "a file is here: nothing is written over it")
        let made = await library.createPlaylist("Bach")
        guard case .done = made else { return XCTFail("not made: \(made)") }
        let stale = await record.replace(here.file, with: here.file)
        XCTAssertFalse(stale, "an edit made meanwhile is never written over")

        let now = await record.current()
        let nowFile = try XCTUnwrap(now).file
        let merged = nowFile.replacingOccurrences(of: "\"Bach\"", with: "\"Bach online\"")
        let replaced = await record.replace(nowFile, with: merged)
        XCTAssertTrue(replaced)
        let after = await record.current()
        XCTAssertEqual(after?.file, merged, "byte for byte what the sync wrote")
        await library.reloadPlaylists()
        XCTAssertEqual(names(library), ["Recital", "Bach online"], "read again after the sync wrote it")
    }

    func testANewPlaylistIsThereAtOnceEmptyAndANameTakenOffersTheOneThereIs() async throws {
        try piece("A waltz", id: "p_a")
        let library = model()
        await library.reload()

        let made = await library.createPlaylist("  Bach  ")
        guard case .done(_, let id?) = made else { return XCTFail("not made: \(made)") }
        XCTAssertEqual(library.shelfPlaylists, [ShelfPlaylist(id: id, name: "Bach", pieces: [])])
        let tab = LibraryPage.of(library.entries, LibraryQuery(), tab: .playlists, picked: nil, playlists: library.shelfPlaylists, locale: Locale(identifier: "en"))
        XCTAssertEqual(tab.groups?.map(\.count), [0], "an empty playlist stays, with 0")

        let again = await library.createPlaylist("bach")
        XCTAssertEqual(again, .taken(ShelfPlaylist(id: id, name: "Bach", pieces: [])), "the one there is, to open")
        XCTAssertEqual(library.shelfPlaylists.count, 1)
        let empty = await library.createPlaylist("   ")
        XCTAssertEqual(empty, .failed)

        library.openPlaylist(id)
        XCTAssertEqual(library.tab, .playlists)
        XCTAssertEqual(library.picked?.playlist, id)
        XCTAssertEqual(library.query.sort, .own, "a playlist opens in the player's own order")
    }

    func testPiecesAreAddedAtTheEndMovedTakenOffAndTheyStayWhenThePlaylistGoes() async throws {
        let first = try piece("A waltz", id: "p_a")
        let second = try piece("B minuet", id: "p_b")
        let third = try piece("C prelude", id: "p_c")
        let library = model()
        await library.reload()
        guard case .done(_, let id?) = await library.createPlaylist("Recital", with: [second]) else { return XCTFail("not made") }

        _ = await library.addToPlaylist(id, [third, first, second])
        XCTAssertEqual(pieces(library, "Recital"), ["p_b", "p_c", "p_a"], "new ones at the end, one already there stays")
        _ = await library.movePieces([first], in: id, before: second)
        XCTAssertEqual(pieces(library, "Recital"), ["p_a", "p_b", "p_c"])
        _ = await library.movePieces([first], in: id, before: nil)
        XCTAssertEqual(pieces(library, "Recital"), ["p_b", "p_c", "p_a"], "to the end")

        library.openPlaylist(id)
        let own = LibraryPage.of(library.entries, library.query, tab: .playlists, picked: library.picked, playlists: library.shelfPlaylists, locale: Locale(identifier: "en"))
        XCTAssertEqual(own.pieces.map(\.title), ["B minuet", "C prelude", "A waltz"], "the player's own order by default")
        let byTitle = LibraryPage.of(library.entries, library.query.sorted(by: .title), tab: .playlists, picked: library.picked, playlists: library.shelfPlaylists, locale: Locale(identifier: "en"))
        XCTAssertEqual(byTitle.pieces.map(\.title), ["A waltz", "B minuet", "C prelude"], "by title from the menu")

        _ = await library.removeFromPlaylist(id, [third])
        XCTAssertEqual(pieces(library, "Recital"), ["p_b", "p_a"])
        XCTAssertEqual(library.entries.count, 3, "taken off the playlist, not out of the library")

        guard case .done = await library.renamePlaylist(id, to: "Concert") else { return XCTFail("not renamed") }
        XCTAssertEqual(names(library), ["Concert"])
        XCTAssertEqual(library.picked?.name, "Concert", "the playlist open shows its new name")

        _ = await library.deletePlaylist(id)
        XCTAssertTrue(library.shelfPlaylists.isEmpty)
        XCTAssertNil(library.picked, "a playlist deleted goes back to the list")
        XCTAssertEqual(library.entries.count, 3, "its pieces stay in the library")
    }

    func testAPieceDeletedGoesFromEveryPlaylist() async throws {
        let first = try piece("A waltz", id: "p_a", on: ["Recital", "Exam"])
        try piece("B minuet", id: "p_b", on: ["Recital"])
        let library = model()
        await library.reload()

        await library.delete(first)

        XCTAssertEqual(pieces(library, "Recital"), ["p_b"])
        XCTAssertEqual(pieces(library, "Exam"), [], "the playlist stays, empty")
    }

    func testThePropertiesCheckmarksPutThePieceOnAndOffAndANewNameMakesAPlaylist() async throws {
        let first = try piece("A waltz", id: "p_a", on: ["Recital", "Exam"])
        try piece("B minuet", id: "p_b", on: ["Exam"])
        let library = model()
        await library.reload()

        let kept = await library.keepPlaylists(of: first, ["recital", "Sight-reading"])

        XCTAssertTrue(kept)
        XCTAssertEqual(pieces(library, "Recital"), ["p_a"], "ticked whatever the letter case: stays")
        XCTAssertEqual(pieces(library, "Exam"), ["p_b"], "unticked: off")
        XCTAssertEqual(pieces(library, "Sight-reading"), ["p_a"], "a new name: a playlist with the piece")
        XCTAssertEqual(library.entries.first { $0.project == "p_a" }?.playlists, ["Recital", "Sight-reading"])
    }

    func testAPieceKnownByAnotherIdBeforeStaysOnItsPlaylists() async throws {
        try piece("A waltz", id: "p_0003", on: ["Recital"])
        let library = model()
        await library.reload()
        try FileManager.default.removeItem(at: folder.appendingPathComponent("A waltz.motiff.json"))
        try piece("A waltz", id: "p_new", formerIds: ["p_0003"])

        await library.reload()

        XCTAssertEqual(pieces(library, "Recital"), ["p_new"], "re-keyed (playlists.rekey)")
    }

    /// E-playlists-6: a later build's file is shown with its one line, and nothing changes it.
    func testALaterBuildsFileIsShownWithOneLineAndNeverChanged() async throws {
        try piece("A waltz", id: "p_a", on: ["Recital"])
        let library = model()
        await library.reload()
        let url = folder.appendingPathComponent(PlaylistsRecord.fileName)
        let newer = try String(contentsOf: url, encoding: .utf8).replacingOccurrences(of: "\"version\": 1", with: "\"version\": 2")
        try Data(newer.utf8).write(to: url)

        await library.reloadPlaylists()

        XCTAssertEqual(library.playlistsFile, .laterBuild)
        XCTAssertEqual(names(library), ["Recital"], "shown")
        XCTAssertFalse(library.playlistsEditable, "the controls are hidden")
        XCTAssertEqual(library.playlistsNote, library.text["library.playlistsReadOnly"])
        library.playlistsNewerOnline = true
        XCTAssertEqual(library.playlistsNote, library.text["library.playlistsReadOnly"], "one line, never two")
        let id = try XCTUnwrap(library.shelfPlaylists.first?.id)
        let made = await library.createPlaylist("Bach")
        let renamed = await library.renamePlaylist(id, to: "Concert")
        let put = await library.playlistsRecord.put(["p_a"], on: ["Exam"])
        XCTAssertEqual([made, renamed], [.failed, .failed])
        XCTAssertFalse(put, "a folder import or a split says it could not")
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), newer, "nothing changed it")
    }

    /// Review 1, finding 2: a file that cannot be read is damaged, not absent: no playlist is made over it, the sync never
    /// writes over it, and one line says so (E-playlists-6).
    func testADamagedFileIsNeverWrittenOverAndSaysSoInOneLine() async throws {
        try piece("A waltz", id: "p_a", on: ["Recital"])
        let url = folder.appendingPathComponent(PlaylistsRecord.fileName)
        let damaged = Data([0xFF, 0xFE, 0x00, 0xC3, 0x28])
        try damaged.write(to: url)
        let library = model()

        await library.reload()

        XCTAssertEqual(library.playlistsFile, .damaged)
        XCTAssertTrue(library.shelfPlaylists.isEmpty)
        XCTAssertFalse(library.playlistsEditable, "the controls are hidden")
        library.playlistsNewerOnline = true
        XCTAssertEqual(library.playlistsNote, library.text["library.playlistsDamaged"], "one line, and a true one")
        let made = await library.createPlaylist("Bach")
        XCTAssertEqual(made, .failed)
        let record = library.playlistsRecord
        let replaced = await record.replace(nil, with: "{}")
        XCTAssertFalse(replaced, "the sync never writes over it")
        let current = await record.current()
        XCTAssertNil(current)
        let put = await record.put(["p_a"], on: ["Exam"])
        XCTAssertFalse(put)
        XCTAssertEqual(try Data(contentsOf: url), damaged, "the bytes are as they were")
    }

    /// An edit whose file changed while music-core worked on it (the sync wrote one meanwhile) is done again on the new
    /// file, so neither change is lost.
    func testAnEditIsDoneAgainOnAFileWrittenWhileMusicCoreWorked() async throws {
        try piece("A waltz", id: "p_a", on: ["Recital"])
        let library = model()
        await library.reload()
        let record = library.playlistsRecord
        var meanwhile = true
        record.core = { call, fields in
            if meanwhile {
                meanwhile = false
                let here = await record.current()
                var online = ["name": "Online"] as [String: Any]
                online["file"] = here?.file
                let written = await PieceCore.answer(.playlistsCreate, online)?["file"] as? String
                _ = await record.replace(here?.file, with: written ?? "")
            }
            return await PieceCore.answer(call, fields)
        }
        defer { record.core = PieceCore.answer }

        let made = await library.createPlaylist("Bach")

        guard case .done = made else { return XCTFail("not made: \(made)") }
        XCTAssertEqual(names(library), ["Recital", "Online", "Bach"], "the file written meanwhile, and the edit done on it")
    }
}
