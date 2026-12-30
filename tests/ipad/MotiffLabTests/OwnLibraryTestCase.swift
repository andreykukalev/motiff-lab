import XCTest

@testable import MotiffLab

/// A test over the real music-core and a library of its own: a folder and defaults no other test has, gone after it with the pieces it
/// opened.
@MainActor
class OwnLibraryTestCase: XCTestCase {
    private(set) var folder: URL!
    private(set) var library: LibraryModel!
    /// The pieces to close after the test.
    var opened: Set<Int32> = []
    private var defaults: UserDefaults!
    private var suite: String { String(describing: type(of: self)) }

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("library-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let folder = folder!
        library = LibraryModel(language: "en", folder: { folder }, defaults: defaults)
    }

    override func tearDown() async throws {
        for id in opened { _ = await MusicCore.run { MusicCore.close(piece: id) } }
        opened = []
        library = nil
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: suite)
    }

    /// Für Elise in the library, on its screen.
    func example() async throws -> OpenPiece {
        let example = try XCTUnwrap(OpenPiece.example)
        let picked = folder.appendingPathComponent("picked-" + example.fileName)
        try example.data.write(to: picked)
        await library.open(.success(picked))
        let piece = try XCTUnwrap(library.piece)
        opened.insert(piece.id)
        return piece
    }
}
