import XCTest
@testable import MotiffLab

/// A label no place carries (brief 4.11.10, «метка без мест остаётся, пока музыкант её не удалит»; decision record 0044;
/// issue #1331): its word is kept beside the pieces (`LabelWordsRecord`), stays in the library's catalogue, is renamed and
/// deleted there with «Вернуть», and a file that cannot be read is never written over.
@MainActor
final class LabelWordsTests: XCTestCase {
    private var folder: URL!
    private var url: URL { folder.appendingPathComponent(LabelWordsRecord.fileName) }

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("LabelWordsTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// The labels of a library with no pieces, over the test's folder.
    private func catalogue() -> LabelCatalogue {
        let folder = folder!
        return LabelCatalogue(library: LibraryModel(language: "ru", folder: { folder }), words: { LabelWordsRecord(folder: folder) })
    }

    private func label(_ name: String, _ day: Int) throws -> PlaceLabelEntry {
        try XCTUnwrap(PlaceLabelEntry(["onset": 0, "end": 1920, "name": name, "at": "2026-12-\(day)T09:00:00Z"]))
    }

    private func names(_ catalogue: LabelCatalogue) -> [String] { catalogue.listed.labels.map { "\($0.name) \($0.places)" } }

    func testALabelTakenOffItsLastPlaceStaysInTheListAndIsOffered() async throws {
        let labels = catalogue()
        let piece = folder.appendingPathComponent("a.motiff.json")
        let put = try label("скачки", 14)
        await labels.keep(piece, labels: [put], previous: [])
        await labels.keep(piece, labels: [], previous: [put])

        XCTAssertEqual(names(labels), ["скачки 0"])
        XCTAssertEqual(labels.listed.recent, ["скачки"], "offered for the next place")
        let found = await labels.search("скач")
        XCTAssertEqual(found.found, ["скачки"])
        let known = await labels.search("Скачки")
        XCTAssertNil(known.create, "there is such a label already")

        // Opened anew, the library has it still.
        let again = catalogue()
        await again.refresh()
        XCTAssertEqual(names(again), ["скачки 0"])
    }

    func testAWordWithNoPlaceIsRenamedAndDeletedWithItsWayBack() async throws {
        let labels = catalogue()
        let words = try [label("скачки", 14), label("трель", 15)]
        await LabelWordsRecord(folder: folder).keep(words)
        await labels.refresh()

        let renamed = try await PolkaLibraryLabelEdit.apply(.rename("скачки", to: "прыжки"), in: labels)
        XCTAssertEqual(names(labels), ["прыжки 0", "трель 0"])
        try await PolkaLibraryLabelEdit.undo(renamed, in: labels)
        XCTAssertEqual(names(labels), ["скачки 0", "трель 0"])

        let deleted = try await PolkaLibraryLabelEdit.apply(.delete("скачки"), in: labels)
        XCTAssertEqual(names(labels), ["трель 0"])
        try await PolkaLibraryLabelEdit.undo(deleted, in: labels)
        XCTAssertEqual(names(labels), ["скачки 0", "трель 0"])
    }

    func testAStepIsNotUndoneOnceTheWordsChanged() async throws {
        let labels = catalogue()
        let record = LabelWordsRecord(folder: folder)
        let (first, later) = try (label("скачки", 14), label("трель", 15))
        await record.keep([first])
        let deleted = try await PolkaLibraryLabelEdit.apply(.delete("скачки"), in: labels)
        await record.keep([later])

        do {
            try await PolkaLibraryLabelEdit.undo(deleted, in: labels)
            XCTFail("the undo must throw")
        } catch is ProjectError {
            await labels.refresh()
            XCTAssertEqual(names(labels), ["трель 0"])
        }
    }

    func testAWordsFileThatCannotBeReadIsNeverWrittenOver() async throws {
        let damaged = Data("{\"format\":\"motiff-lab-labels\"}".utf8)
        try damaged.write(to: url)
        let labels = catalogue()
        let put = try label("скачки", 14)

        await labels.keep(folder.appendingPathComponent("a.motiff.json"), labels: [put], previous: [])

        XCTAssertEqual(names(labels), [])
        XCTAssertEqual(try Data(contentsOf: url), damaged)
    }
}
