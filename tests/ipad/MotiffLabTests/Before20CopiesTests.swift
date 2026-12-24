import XCTest
@testable import MotiffLab

/// The copy of a project file from before 2.0 (Andrei's answer 3 of 22.12.2026, `Before20Copies`): made once, before 2.0
/// saves the piece, beside the project files where the library does not list it, and never written again.
final class Before20CopiesTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("Before20CopiesTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    /// A project file's head as music-core writes it, of the version given, with something after it to tell two apart.
    private func file(version: Int, work: String = "a") -> Data {
        Data("{\n  \"format\": \"motiff-lab-project\",\n  \"version\": \(version),\n  \"minReader\": 18,\n  \"id\": \"p_1\",\n  \"work\": \"\(work)\"\n}".utf8)
    }

    private func write(_ data: Data, as name: String) throws -> URL {
        let url = folder.appendingPathComponent(name + ProjectFiles.suffix)
        try data.write(to: url, options: .atomic)
        return url
    }

    private func copy(of name: String) -> Data? {
        try? Data(contentsOf: Before20Copies.folder(in: folder).appendingPathComponent(name + ProjectFiles.suffix))
    }

    func off_testAFileFromBefore20IsCopiedAsItIsAndAFileOf20IsNot() async throws {
        let earlier = try write(file(version: 24), as: "Minuet")
        _ = try write(file(version: 25), as: "Prelude")
        _ = try write(file(version: 26), as: "Later")

        await Before20Copies.keepAll(in: folder)

        XCTAssertEqual(copy(of: "Minuet"), file(version: 24))
        XCTAssertEqual(try Data(contentsOf: earlier), file(version: 24), "the file itself stays as it was")
        XCTAssertNil(copy(of: "Prelude"))
        XCTAssertNil(copy(of: "Later"))
    }

    func off_testTheCopyIsMadeOnceAndNeverWrittenAgain() async throws {
        let url = try write(file(version: 23, work: "from 1.19"), as: "Minuet")
        await Before20Copies.keepAll(in: folder)

        // 2.0 saves the piece: the copy stays 1.x's, also on every later look.
        try file(version: 25, work: "saved by 2.0").write(to: url, options: .atomic)
        await Before20Copies.keepAll(in: folder)
        XCTAssertEqual(copy(of: "Minuet"), file(version: 23, work: "from 1.19"))

        // Even another file from before 2.0 under the same name does not replace it.
        try file(version: 24, work: "another").write(to: url, options: .atomic)
        XCTAssertFalse(Before20Copies.keep(url))
        XCTAssertEqual(copy(of: "Minuet"), file(version: 23, work: "from 1.19"))
    }

    func off_testTheLibraryDoesNotListTheCopies() async throws {
        _ = try write(file(version: 24), as: "Minuet")

        await Before20Copies.keepAll(in: folder)

        XCTAssertEqual(ProjectFiles.list(in: folder).map(\.url.lastPathComponent), ["Minuet" + ProjectFiles.suffix])
        XCTAssertNotNil(copy(of: "Minuet"))
    }

    func off_testAFileWhoseHeadNamesNoVersionIsCopiedAndAMissingOneIsNot() throws {
        let odd = try write(Data("{ \"format\": \"motiff-lab-project\" }".utf8), as: "Odd")

        XCTAssertTrue(Before20Copies.isBefore20(odd))
        XCTAssertTrue(Before20Copies.keep(odd))
        XCTAssertFalse(Before20Copies.keep(folder.appendingPathComponent("Gone" + ProjectFiles.suffix)))
    }
}
