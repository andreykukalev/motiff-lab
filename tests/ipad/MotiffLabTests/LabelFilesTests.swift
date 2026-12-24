import XCTest
@testable import MotiffLab

/// A label of a приём renamed or deleted in every piece at once (brief 4.11.10, decision record 0044; `LabelFiles`):
/// every file that carries it is written, a file that cannot be written leaves the others as they were, the piece on
/// the screen takes the step on itself, and the step is undone in every file unless one changed since. A project's
/// summary carries its labels to the library.
final class LabelFilesTests: XCTestCase {
    private var pieces: [Int32] = []
    private var files: [URL] = []

    override func tearDown() async throws {
        for piece in pieces { MusicCore.close(piece: piece) }
        for file in files { try? FileManager.default.removeItem(at: file) }
    }

    private struct Failed: Error {}

    /// The kit's piece open in music-core with `labels` put on bars of it, and its project file in a temporary place.
    private func labelled(_ labels: [(onset: Int, end: Int, name: String)]) throws -> (piece: Int32, url: URL) {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let opened = try XCTUnwrap(facadeObject(MusicCore.open(fileName: example.fileName, data: example.data)))
        let piece = Int32(opened["piece"] as? Int ?? 0)
        XCTAssertGreaterThan(piece, 0, "\(opened)")
        pieces.append(piece)
        for (day, label) in labels.enumerated() {
            let request = facadeRequest([
                "add": ["place": ["onset": label.onset, "end": label.end], "name": label.name],
                "now": "2026-12-\(14 + day)T09:00:00Z",
            ])
            XCTAssertNil(facadeObject(MusicCore.call(piece: piece, "labels.edit", request))?["error"])
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("labels-\(UUID().uuidString).motiff.json")
        try Data(MusicCore.call(piece: piece, "project.save").utf8).write(to: url)
        files.append(url)
        return (piece, url)
    }

    private func names(_ url: URL) async throws -> [String] {
        let read = await PieceSummary.read(url)
        return try XCTUnwrap(read).labels.map(\.name)
    }

    func off_testAProjectsSummaryCarriesItsLabels() async throws {
        let (_, url) = try labelled([(2880, 5760, "перелёт левой"), (2880, 5760, "сексты")])
        let (_, plain) = try labelled([])

        let read = await PieceSummary.read(url)
        let summary = try XCTUnwrap(read)
        XCTAssertEqual(summary.labels.map(\.name), ["перелёт левой", "сексты"])
        XCTAssertEqual(summary.labels.first.map { [$0.onset, $0.end] }, [2880, 5760])
        XCTAssertEqual(summary.labels.first?.at, "2026-12-14T09:00:00.0000000+00:00")
        let none = try await names(plain)
        XCTAssertEqual(none, [], "a piece with no labels says nothing of them")
    }

    func off_testALabelIsRenamedInEveryFileAndTheStepIsUndoneInEveryFile() async throws {
        let (_, first) = try labelled([(2880, 5760, "перелёт левой"), (7200, 8640, "сексты")])
        let (_, second) = try labelled([(0, 2880, "Перелет левой")])
        let (_, other) = try labelled([(0, 2880, "трель")])
        let dated = Date(timeIntervalSince1970: 1_700_000_000)
        try FileManager.default.setAttributes([.modificationDate: dated], ofItemAtPath: first.path)
        let untouched = try Data(contentsOf: other)

        let step = try await LabelFiles.apply(.rename("ПЕРЕЛЁТ ЛЕВОЙ", to: "скачки"), to: [first, second, other], language: "ru")

        XCTAssertEqual(Set(step.files.map(\.url)), [first, second], "only the files the label is in are written")
        let renamedFirst = try await names(first)
        let renamedSecond = try await names(second)
        XCTAssertEqual(renamedFirst, ["скачки", "сексты"])
        XCTAssertEqual(renamedSecond, ["скачки"])
        XCTAssertEqual(try Data(contentsOf: other), untouched)
        XCTAssertEqual(try first.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, dated, "the file keeps its date")

        let redo = try await LabelFiles.undo(step, language: "ru")
        let undoneFirst = try await names(first)
        let undoneSecond = try await names(second)
        XCTAssertEqual(undoneFirst, ["перелёт левой", "сексты"])
        XCTAssertEqual(undoneSecond, ["Перелет левой"], "each piece gets its own spelling back")
        _ = try await LabelFiles.undo(redo, language: "ru")
        let redone = try await names(second)
        XCTAssertEqual(redone, ["скачки"])
    }

    func off_testAFileThatCannotBeWrittenLeavesEveryFileAsItWas() async throws {
        let (_, first) = try labelled([(2880, 5760, "перелёт левой")])
        let (_, second) = try labelled([(0, 2880, "перелёт левой")])
        let before = try [first, second].map { try Data(contentsOf: $0) }
        var writes = 0
        let failing: LabelFiles.Writing = { text, url in
            writes += 1
            // The second file's write fails; the write that puts the first back is let through.
            if writes == 2 { throw Failed() }
            try PieceDetailsFile.write(text, to: url)
        }

        do {
            _ = try await LabelFiles.apply(.delete("перелёт левой"), to: [first, second], language: "en", write: failing)
            XCTFail("the edit must throw")
        } catch is Failed {
            // The write's own failure comes through, once the first file is back.
        }

        XCTAssertEqual(writes, 3, "the first file was written, then put back")
        XCTAssertEqual(try [first, second].map { try Data(contentsOf: $0) }, before)
    }

    func off_testAnUndoIsRefusedWholeOnceAPiecesLabelsChanged() async throws {
        let (_, first) = try labelled([(2880, 5760, "перелёт левой")])
        let (_, second) = try labelled([(0, 2880, "перелёт левой")])
        let step = try await LabelFiles.apply(.delete("перелёт левой"), to: [first, second], language: "ru")
        // Another device's copy of the second piece came in since, with a label of its own.
        let (_, changed) = try labelled([(0, 2880, "трель")])
        try Data(contentsOf: changed).write(to: second)
        let before = try [first, second].map { try Data(contentsOf: $0) }

        do {
            _ = try await LabelFiles.undo(step, language: "ru")
            XCTFail("the undo must throw")
        } catch let error as ProjectError {
            XCTAssertEqual(error.message, "Метки с тех пор изменились, этот шаг уже не отменить.")
        }
        XCTAssertEqual(try [first, second].map { try Data(contentsOf: $0) }, before, "no file is written")
    }

    func off_testThePieceOnTheScreenTakesTheStepOnItselfSoItsNextSaveKeepsIt() async throws {
        let (piece, url) = try labelled([(2880, 5760, "перелёт левой")])
        let (_, closed) = try labelled([(0, 2880, "перелёт левой")])
        let open = LabelFiles.Open(piece: piece, url: url)

        let step = try await LabelFiles.apply(.rename("перелёт левой", to: "скачки"), to: [url, closed], open: open, language: "ru")
        // The screen's save as the piece is left.
        try await ProjectFiles.save(piece: piece, to: url)

        XCTAssertEqual(Set(step.files.map(\.url)), [url, closed])
        let onScreen = try await names(url)
        let inFile = try await names(closed)
        XCTAssertEqual(onScreen, ["скачки"])
        XCTAssertEqual(inFile, ["скачки"])

        _ = try await LabelFiles.undo(step, open: open, language: "ru")
        try await ProjectFiles.save(piece: piece, to: url)
        let undone = try await names(url)
        XCTAssertEqual(undone, ["перелёт левой"])
    }
}
