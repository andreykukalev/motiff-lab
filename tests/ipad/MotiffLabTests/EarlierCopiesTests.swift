import XCTest
@testable import MotiffLab

/// The copy of a project file an earlier build wrote (Andrei's answers of 22.12.2026 and 25.12.2026, `EarlierCopies`):
/// made once, before this build saves the piece, beside the project files where the library does not list it, and never
/// written again.
final class EarlierCopiesTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("EarlierCopiesTests-\(UUID().uuidString)")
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

    private func copy(of name: String, in step: EarlierCopies.Step = EarlierCopies.before20) -> Data? {
        try? Data(contentsOf: step.folder(in: folder).appendingPathComponent(name + ProjectFiles.suffix))
    }

    func testAnEarlierFileIsCopiedAsItIsToTheFolderOfItsStepAndAFileOfTodayIsNot() async throws {
        let earlier = try write(file(version: 24), as: "Minuet")
        _ = try write(file(version: 25), as: "Prelude")
        _ = try write(file(version: 26), as: "Waltz")
        _ = try write(file(version: 27), as: "Étude")
        _ = try write(file(version: 28), as: "Today")
        _ = try write(file(version: 29), as: "Later")

        await EarlierCopies.keepAll(in: folder)

        XCTAssertEqual(copy(of: "Minuet"), file(version: 24))
        XCTAssertNil(copy(of: "Minuet", in: EarlierCopies.before128), "one copy, in the folder of the first step it is before")
        XCTAssertEqual(try Data(contentsOf: earlier), file(version: 24), "the file itself stays as it was")
        XCTAssertEqual(copy(of: "Prelude", in: EarlierCopies.before128), file(version: 25))
        XCTAssertEqual(copy(of: "Waltz", in: EarlierCopies.before128), file(version: 26))
        XCTAssertEqual(copy(of: "Étude", in: EarlierCopies.before132), file(version: 27))
        for name in ["Prelude", "Waltz", "Étude", "Today", "Later"] { XCTAssertNil(copy(of: name), name) }
        for name in ["Étude", "Today", "Later"] { XCTAssertNil(copy(of: name, in: EarlierCopies.before128), name) }
        for name in ["Prelude", "Waltz", "Today", "Later"] { XCTAssertNil(copy(of: name, in: EarlierCopies.before132), name) }
    }

    /// The piece from 1.x that 2.0 saved, with its copy from then, is copied again as 1.27 left it: the first copy stays.
    func testACopyFromBefore20DoesNotStandForTheFile127Left() async throws {
        let url = try write(file(version: 24, work: "from 1.23"), as: "Minuet")
        await EarlierCopies.keepAll(in: folder)
        try file(version: 26, work: "marked in 1.27").write(to: url, options: .atomic)

        await EarlierCopies.keepAll(in: folder)
        try file(version: 27, work: "saved by 1.28").write(to: url, options: .atomic)
        await EarlierCopies.keepAll(in: folder)

        XCTAssertEqual(copy(of: "Minuet"), file(version: 24, work: "from 1.23"))
        XCTAssertEqual(copy(of: "Minuet", in: EarlierCopies.before128), file(version: 26, work: "marked in 1.27"))
    }

    /// The version music-core writes today is before no step: a piece this build saved is not copied.
    func testWhatThisBuildWritesIsNotCopied() throws {
        let answer = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(MusicCore.version().utf8)) as? [String: Any])
        let today = try write(file(version: try XCTUnwrap(answer["projectFile"] as? Int)), as: "Today")
        XCTAssertNil(EarlierCopies.step(of: today))
    }

    func testTheCopyIsMadeOnceAndNeverWrittenAgain() async throws {
        let url = try write(file(version: 23, work: "from 1.19"), as: "Minuet")
        await EarlierCopies.keepAll(in: folder)

        // 2.0 saves the piece: the copy stays 1.x's, also on every later look.
        try file(version: 27, work: "saved by 2.0").write(to: url, options: .atomic)
        await EarlierCopies.keepAll(in: folder)
        XCTAssertEqual(copy(of: "Minuet"), file(version: 23, work: "from 1.19"))

        // Even another file from before 2.0 under the same name does not replace it.
        try file(version: 24, work: "another").write(to: url, options: .atomic)
        XCTAssertFalse(EarlierCopies.keep(url))
        XCTAssertEqual(copy(of: "Minuet"), file(version: 23, work: "from 1.19"))
    }

    func testTheLibraryDoesNotListTheCopies() async throws {
        _ = try write(file(version: 24), as: "Minuet")

        await EarlierCopies.keepAll(in: folder)

        XCTAssertEqual(ProjectFiles.list(in: folder).map(\.url.lastPathComponent), ["Minuet" + ProjectFiles.suffix])
        XCTAssertNotNil(copy(of: "Minuet"))
    }

    func testAFileWhoseHeadNamesNoVersionIsCopiedAndAMissingOneIsNot() throws {
        let odd = try write(Data("{ \"format\": \"motiff-lab-project\" }".utf8), as: "Odd")

        XCTAssertEqual(EarlierCopies.step(of: odd), EarlierCopies.before20)
        XCTAssertTrue(EarlierCopies.keep(odd))
        XCTAssertFalse(EarlierCopies.keep(folder.appendingPathComponent("Gone" + ProjectFiles.suffix)))
    }
}
