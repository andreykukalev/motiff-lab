import XCTest
@testable import MotiffLab

/// The calls on packages through the C function, as the app makes them (decision record 0051): a package made, looked into and
/// its piece made ready; progress, cancelling, and a file that is no package.
final class PackageCoreTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("PackageCoreTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private var package: URL { folder.appendingPathComponent("package") }

    /// The kit's piece with a bookmark, as a saved project file.
    private func piece() async throws -> URL {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let file = await MusicCore.run {
            let piece = Int32(facadeObject(MusicCore.open(fileName: example.fileName, data: example.data))?["piece"] as? Int ?? 0)
            defer { MusicCore.close(piece: piece) }
            return MusicCore.call(piece: piece, "project.save")
        }
        let url = folder.appendingPathComponent("sent" + ProjectFiles.suffix)
        try Data(file.utf8).write(to: url)
        return url
    }

    private func make(_ piece: URL, progress: @escaping @Sendable (PackageProgress) -> Void = { _ in }) async -> Result<PackageContents, PackageFailure> {
        await PackageCore.call(.make, ["to": package.path, "app": "1.39", "pieces": [["file": piece.path]]], as: PackageContents.self, progress: progress)
    }

    func testAPieceGoesThroughAPackageAndComesOutNew() async throws {
        let told = ProgressTold()
        let made = try await make(piece(), progress: { told.add($0) }).get()
        XCTAssertEqual(made.pieces.map(\.notes), [true])
        XCTAssertEqual(made.for, "another")
        XCTAssertEqual(told.last, PackageProgress(pieces: 1, bytes: 0))

        let seen = try await PackageCore.call(.look, ["file": package.path], as: PackageContents.self).get()
        XCTAssertEqual(seen, made)

        let ready = try await PackageCore.call(.add, ["file": package.path, "folder": folder.path], as: PackageReady.self).get()
        let piece = try XCTUnwrap(ready.pieces.first)
        XCTAssertTrue(piece.new)
        XCTAssertNil(piece.layer)
        let file = try Data(contentsOf: URL(fileURLWithPath: XCTUnwrap(piece.file)))
        let summary = await PieceSummary.read(file)
        XCTAssertEqual(summary?.id, piece.id)
    }

    func testACancelledCallStops() async throws {
        let piece = try await piece()
        let making = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await make(piece)
        }
        let made = await making.value
        XCTAssertEqual(made, .failure(.stopped))
    }

    func testAnotherKindOfFileAndAFileThatIsGoneAreToldApart() async throws {
        let piece = try await piece()
        let other = await PackageCore.call(.look, ["file": piece.path], as: PackageContents.self)
        XCTAssertEqual(other, .failure(.notAPackage))

        let gone = await PackageCore.call(.look, ["file": package.path], as: PackageContents.self)
        guard case .failure(.files) = gone else { return XCTFail("\(gone)") }
    }
}

/// What a call told of its progress, from its own thread.
private final class ProgressTold: @unchecked Sendable {
    private let lock = NSLock()
    private var told: [PackageProgress] = []

    var last: PackageProgress? { lock.withLock { told.last } }

    func add(_ step: PackageProgress) { lock.withLock { told.append(step) } }
}
