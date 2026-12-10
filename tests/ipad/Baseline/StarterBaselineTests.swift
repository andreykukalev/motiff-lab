import XCTest

@testable import MotiffLab

/// LIB-04, LIB-02 and ADD-01 as 1.17 changed them (docs/ux-baseline.md; the plan of 1.17 «Перед 2.0», item 2 (#62), Andrei's
/// «поищи ещё, что осталось, и доделай» of 2026-12-08 09:28 UTC; built by the lane starter, #972): «Начать с классики», the
/// pieces the app carries added as ordinary pieces of the library, once, and Für Elise among them still the example, in
/// Russian, through the library's model over an empty folder of its own and music-core. The cards drawn, «Об источнике»'s
/// popover, «Добавить пьесу»'s menu and where the row shows are the device's.
@MainActor
final class StarterBaselineTests: XCTestCase {
    private let russian = UIText(language: "ru")
    private var folder: URL!
    private var defaults: UserDefaults!
    /// The pieces opened in music-core for a test.
    private var opened: [Int32] = []

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("starter-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "StarterBaselineTests"))
        defaults.removePersistentDomain(forName: "StarterBaselineTests")
    }

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: "StarterBaselineTests")
    }

    /// The library of this test's folder, in Russian.
    private func library() -> LibraryModel {
        let folder = folder!
        return LibraryModel(text: russian, folder: { folder }, defaults: defaults)
    }

    /// The piece the library has on screen after a tap, kept to close.
    private func shown(_ library: LibraryModel) throws -> OpenPiece {
        let piece = try XCTUnwrap(library.piece, library.problem ?? "nothing opened")
        opened.append(piece.id)
        return piece
    }

    /// LIB-04 with ADD-01: four pieces besides Für Elise, from open editions in the public domain, in the app; a tap adds a
    /// copy titled in the interface's language, with its composer and the tag «Классика», and opens it; tapped again the copy
    /// here opens, never a second; deleted, the next tap adds it anew. «Об источнике» leaves out what the edition does not name.
    func testLIB04StartWithTheClassicsAddsACopyOnceAndOpensIt() async throws {
        XCTAssertEqual([russian["starter.title"], russian["starter.added"], russian["starter.about"], russian["starter.tag"]],
                       ["Начать с классики", "В библиотеке", "Об источнике", "Классика"])
        XCTAssertEqual(StarterPieces.others.map { $0.title.of("ru") },
                       ["Менуэт соль мажор, BWV Anh. 114", "Старинная французская песенка, op. 39 № 16", "Прелюдия до мажор, BWV 846",
                        "Прелюдия ми минор, op. 28 № 4"],
                       "the first-launch page's cards and «Добавить пьесу»'s «Начать с классики»")
        XCTAssertEqual(StarterPieces.all.first, StarterPieces.example, "Für Elise first under a small library")
        for piece in StarterPieces.all {
            XCTAssertEqual(piece.source.licence, "Public Domain", piece.id)
            XCTAssertNotNil(piece.data, "\(piece.id) is in the app: no network needed")
        }
        XCTAssertEqual(StarterShelf.quietFrom, 5, "under the library's pieces while it holds 1 to 4")

        let library = library()
        let minuet = try XCTUnwrap(StarterPieces.all.first { $0.id == "petzold-minuet-g" }, "the minuet is in the app")
        XCTAssertNil(library.copy(of: minuet), "no copy yet: no «В библиотеке»")
        await library.openStarter(minuet)
        let piece = try shown(library)
        let entry = try XCTUnwrap(library.entries.first, "an ordinary piece of the library")
        XCTAssertEqual(entry.title, "Менуэт соль мажор, BWV Anh. 114")
        XCTAssertEqual(entry.composer, "Кристиан Петцольд")
        XCTAssertEqual(entry.tags, ["Классика"])
        let file = try XCTUnwrap(piece.file)
        XCTAssertEqual(library.copy(of: minuet), file, "its card marked «В библиотеке»")

        library.piece = nil
        await library.openStarter(minuet)
        let again = try shown(library)
        XCTAssertEqual(again.file, file, "tapped again: the copy here opens")
        XCTAssertEqual(ProjectFiles.list(in: folder).count, 1, "never a second copy")

        library.piece = nil
        await library.delete(file)
        XCTAssertNil(library.copy(of: minuet), "deleted: none here")
        await library.openStarter(minuet)
        let anew = try shown(library)
        XCTAssertEqual(library.copy(of: minuet), anew.file, "the next tap adds it anew")

        XCTAssertEqual(StarterSource.facts(minuet.source, russian).map(\.label), ["Издание", "По изданию", "Набор"])
        let prelude = try XCTUnwrap(StarterPieces.all.first { $0.id == "bach-prelude-c" })
        XCTAssertEqual(StarterSource.facts(prelude.source, russian).map(\.label), ["Издание", "Набор"],
                       "no printed edition named: no empty line")
    }

    /// LIB-02: «Начать с «К Элизе»» and «Демо-пьеса «К Элизе»» add Für Elise as a piece of the library, Beethoven's, tagged
    /// «Классика», still the example on which its first hints start; pressed again its copy opens, never a second.
    func testLIB02FurEliseIsAddedOnceAndStaysTheExample() async throws {
        XCTAssertEqual(russian["library.demo"], "Демо-пьеса «К Элизе»")
        let library = library()
        let example = try XCTUnwrap(StarterPieces.example, "Für Elise is in the app")
        await library.openStarter(example)
        let piece = try shown(library)
        XCTAssertEqual(piece.title, "Für Elise")
        XCTAssertEqual(library.entries.first?.composer, "Людвиг ван Бетховен")
        XCTAssertEqual(library.entries.first?.tags, ["Классика"])
        XCTAssertTrue(FirstHints.onExample(piece), "the example, where its first hints start (VIEW-19)")

        library.piece = nil
        await library.openStarter(example)
        let again = try shown(library)
        XCTAssertEqual(again.file, piece.file, "its copy opens")
        XCTAssertEqual(ProjectFiles.list(in: folder).count, 1, "never a second copy")
    }
}
