import XCTest

@testable import MotiffLab

/// The library's playlists as the baseline of 1.7 names them (docs/ux-baseline.md, LIB-01, provisional): through the
/// library's model over music-core, on pieces in a folder of their own. Every edit, the move from earlier builds and a
/// file a later build saved, case by case: LibraryPlaylistsTests.
@MainActor
final class PlaylistsBaselineTests: XCTestCase {
    private static let suite = "PlaylistsBaselineTests"
    private var folder: URL!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("playlists-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: Self.suite))
        defaults.removePersistentDomain(forName: Self.suite)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: Self.suite)
    }

    /// A library on the folder, as the app opens one.
    private func openLibrary() async -> LibraryModel {
        let folder = folder!
        let library = LibraryModel(text: UIText(language: "ru"), folder: { folder }, defaults: defaults)
        await library.reload()
        return library
    }

    /// The kit's Für Elise saved in the folder under its own project id, as a piece the library lists.
    private func shelve(_ id: String) throws -> URL {
        let example = try XCTUnwrap(KitPiece.example)
        let answer = facadeObject(MusicCore.open(fileName: example.fileName, data: example.data, request: #"{"id": "\#(id)"}"#))
        let number = try XCTUnwrap((answer?["piece"] as? NSNumber)?.int32Value)
        defer { MusicCore.close(piece: number) }
        let url = folder.appendingPathComponent("\(id).motiff.json")
        try Data(MusicCore.call(piece: number, "project.save").utf8).write(to: url)
        return url
    }

    /// LIB-01: a playlist is made empty and kept in a file of its own beside the pieces; a name taken offers the one there
    /// is; pieces go at the end, once, move and come off, and stay in the library, as they do when the playlist goes.
    func testLIB01PlaylistsAreARecordOfTheirOwnInThePlayersOrder() async throws {
        let waltz = try shelve("p_waltz")
        let minuet = try shelve("p_minuet")
        let prelude = try shelve("p_prelude")
        let library = await openLibrary()
        XCTAssertTrue(library.playlistsEditable)

        guard case .done(_, let id?) = await library.createPlaylist("Урок") else { return XCTFail("«Новый плейлист» made nothing") }
        XCTAssertEqual(library.shelfPlaylists, [ShelfPlaylist(id: id, name: "Урок", pieces: [])], "empty, and it stays")
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent(PlaylistsRecord.fileName).path),
                      "a file of its own beside the project files")
        let taken = await library.createPlaylist("урок")
        XCTAssertEqual(taken, .taken(ShelfPlaylist(id: id, name: "Урок", pieces: [])), "whatever the letter case: «Открыть его»")

        _ = await library.addToPlaylist(id, [minuet, waltz])
        _ = await library.addToPlaylist(id, [prelude, minuet])
        XCTAssertEqual(library.shelfPlaylists.first?.pieces, ["p_minuet", "p_waltz", "p_prelude"], "each at the end, once")
        _ = await library.movePieces([prelude], in: id, before: minuet)
        _ = await library.removeFromPlaylist(id, [waltz])
        XCTAssertEqual(library.shelfPlaylists.first?.pieces, ["p_prelude", "p_minuet"], "dragged first; «Убрать из плейлиста»")
        XCTAssertEqual(library.entries.count, 3, "the piece taken off stays in the library")

        _ = await library.renamePlaylist(id, to: "Концерт")
        let next = await openLibrary()
        XCTAssertEqual(next.shelfPlaylists, [ShelfPlaylist(id: id, name: "Концерт", pieces: ["p_prelude", "p_minuet"])],
                       "the library opened again reads the same playlists, in the same order")
        _ = await next.deletePlaylist(id)
        XCTAssertTrue(next.shelfPlaylists.isEmpty)
        XCTAssertEqual(next.entries.count, 3, "«Пьесы останутся в библиотеке.»")

        let text = UIText(language: "ru")
        XCTAssertEqual(
            ["library.newPlaylist", "library.playlistOpen", "library.addPieces", "library.orderOwn", "library.removeFromPlaylist",
             "library.playlistRename", "library.playlistDelete", "library.playlistDeleteMessage", "library.toPlaylist"].map { text[$0] },
            ["Новый плейлист", "Открыть его", "Добавить пьесы", "Свой порядок", "Убрать из плейлиста",
             "Переименовать", "Удалить плейлист", "Пьесы останутся в библиотеке.", "В плейлист…"]
        )
        XCTAssertEqual(text.format("library.playlistTaken", "Урок"), "Плейлист «Урок» уже есть.")
    }
}
