import XCTest
@testable import MotiffLab

/// Test 34 of the assignment of 2026-12-29 (E-sync-9): a piece changed on this iPad meets a copy a later build saved
/// online. That one takes the piece read-only, this iPad's waits (`WaitingCopies`) and joins it once the app is updated:
/// nothing is lost, and the library never holds the piece twice.
extension CloudSyncTests {
    private var waiting: WaitingCopies { WaitingCopies(records: records) }

    /// The kit's piece with the musician's phrases between the ticks given.
    private func marked(_ id: String, _ phrases: [Range<Int>]) throws -> String {
        try edited(try projectFile(id: id)) { object in
            var workspace = object["workspace"] as? [String: Any] ?? [:]
            workspace["phrases"] = ["spans": phrases.map { ["onset": $0.lowerBound, "duration": $0.count] }, "cuts": [], "names": [], "partNames": []] as [String: Any]
            object["workspace"] = workspace
        }
    }

    private func ends(_ file: Data) throws -> [Int]? {
        let object = try JSONSerialization.jsonObject(with: file) as? [String: Any]
        return (((object?["workspace"] as? [String: Any])?["phrases"] as? [String: Any])?["spans"] as? [[String: Int]])?.map { ($0["onset"] ?? 0) + ($0["duration"] ?? 0) }
    }

    /// This iPad marked the phrase up to 1920 since both last agreed, the later build the one after it, to 3840; one pass has met both.
    private func metALaterBuild(_ id: String) async throws -> URL {
        let here = folder.appendingPathComponent("Elise.motiff.json")
        try Data(try marked(id, [0..<1920]).utf8).write(to: here)
        known(id, base: try projectFile(id: id))
        try answersWithALaterBuild(id)

        let outcome = await sync().run()

        XCTAssertTrue(outcome.changed)
        XCTAssertEqual(outcome.conflicts, [])
        return here
    }

    private func answersWithALaterBuild(_ id: String) throws {
        StubAPI.reset(try listing(id, savedAt: "2020-01-02T09:00:00+00:00").merging([
            try url("projects/" + id): .init(status: 200, body: Data(try laterBuild(try marked(id, [1920..<3840])).utf8), headers: ["ETag": "\"e2\""]),
            try "PUT " + url("projects/" + id): .init(status: 204, body: Data(), headers: ["ETag": "\"e3\""]),
        ]) { first, _ in first })
    }

    /// The update, as far as the sync sees it: the file here is one this build saves.
    private func update(_ file: URL) throws {
        let updated = try edited(try String(contentsOf: file, encoding: .utf8)) { object in
            object["version"] = 28
            object["future"] = nil
        }
        try Data(updated.utf8).write(to: file)
    }

    func testALaterBuildsCopyOnlineTakesThePieceAndThisIPadsWaitsWithNoSecondPiece() async throws {
        let id = "p_" + String(repeating: "l", count: 32)
        let here = try await metALaterBuild(id)

        for pass in 1...2 {
            XCTAssertFalse(StubAPI.requests.contains { $0.httpMethod == "PUT" }, "nothing goes over a later build's copy (pass \(pass))")
            XCTAssertEqual(ProjectFiles.list(in: folder).map(\.url.lastPathComponent), [here.lastPathComponent])
            let kept = await PieceSummary.read(here)
            XCTAssertEqual(kept?.readOnly, true)
            XCTAssertEqual(try ends(try Data(contentsOf: here)), [3840])
            XCTAssertTrue(waiting.has(id))
            // The next pass changes nothing: the copy waits on.
            let next = await sync().run()
            XCTAssertFalse(next.changed)
        }
    }

    func testAfterTheUpdateBothIPadsWorkIsInTheOnePieceAndGoesOnline() async throws {
        let id = "p_" + String(repeating: "u", count: 32)
        let here = try await metALaterBuild(id)
        try update(here)

        let outcome = await sync().run()

        XCTAssertTrue(outcome.changed)
        XCTAssertEqual(outcome.conflicts, [])
        XCTAssertEqual(ProjectFiles.list(in: folder).count, 1)
        XCTAssertEqual(try ends(try Data(contentsOf: here)), [1920, 3840])
        XCTAssertFalse(waiting.has(id))
        let put = try XCTUnwrap(StubAPI.requests.firstIndex { $0.httpMethod == "PUT" })
        XCTAssertEqual(StubAPI.requests[put].value(forHTTPHeaderField: "If-Match"), "\"e2\"", "over the copy it fetched")
        XCTAssertEqual(try ends(StubAPI.bodies[put]), [1920, 3840])
    }

    /// Offline after the update the two merge all the same; a piece on the screen is left to its screen.
    func testTheCopyJoinsItsPieceOfflineButNotWhileThePieceIsOpen() async throws {
        let id = "p_" + String(repeating: "o", count: 32)
        let here = try await metALaterBuild(id)
        try update(here)
        StubAPI.reset()
        var open = sync()
        open.inUse = { [here.lastPathComponent] }

        let left = await open.run()

        XCTAssertFalse(left.changed)
        XCTAssertTrue(waiting.has(id))

        let joined = await sync().run()

        XCTAssertTrue(joined.changed)
        XCTAssertFalse(waiting.has(id))
        XCTAssertEqual(try ends(try Data(contentsOf: here)), [1920, 3840])
    }

    /// A piece opened and changed while the two merge is not written over: the copy waits for the next pass.
    func testAnEditMadeWhileTheCopyJoinsIsKept() async throws {
        let id = "p_" + String(repeating: "e", count: 32)
        let here = try await metALaterBuild(id)
        try update(here)
        StubAPI.reset()
        let edit = try marked(id, [1920..<3840, 3840..<5760])
        var editing = sync()
        // Asked once the merge is worked out: the musician opened the piece, marked one more phrase and left.
        editing.inUse = {
            try? Data(edit.utf8).write(to: here)
            return []
        }

        let left = await editing.run()

        XCTAssertFalse(left.changed)
        XCTAssertTrue(waiting.has(id))
        XCTAssertEqual(try ends(try Data(contentsOf: here)), [3840, 5760])

        _ = await sync().run()

        XCTAssertFalse(waiting.has(id))
        XCTAssertEqual(try ends(try Data(contentsOf: here)), [1920, 3840, 5760])
    }

    /// The app ended between writing the later build's copy here and its record, and that build saved again: the piece
    /// follows it, and this iPad's copy waits as it was.
    func testALaterBuildsCopyHereNeverHoldsUpItsPieceNorTheCopyThatWaits() async throws {
        let id = "p_" + String(repeating: "k", count: 32)
        let here = try await metALaterBuild(id)
        known(id, base: try projectFile(id: id))
        StubAPI.reset(try listing(id, savedAt: "2020-01-03T09:00:00+00:00").merging([
            try url("projects/" + id): .init(status: 200, body: Data(try laterBuild(try marked(id, [1920..<3840, 3840..<5760])).utf8), headers: ["ETag": "\"e3\""]),
        ]) { first, _ in first })

        _ = await sync().run()

        XCTAssertEqual(ProjectFiles.list(in: folder).count, 1)
        XCTAssertEqual(try ends(try Data(contentsOf: here)), [3840, 5760])
        let kept = WaitingCopies.folder(for: records).appendingPathComponent(ProjectFiles.safe(id) + ".json")
        XCTAssertEqual(try ends(try Data(contentsOf: kept)), [1920])
    }

    func testDeletingThePieceDropsItsWaitingCopy() async throws {
        let id = "p_" + String(repeating: "d", count: 32)
        let here = try await metALaterBuild(id)
        try FileManager.default.removeItem(at: here)

        CloudSync.markDeletedHere(id, recordsURL: records)

        XCTAssertFalse(waiting.has(id))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: WaitingCopies.folder(for: records).path), [])
    }

    /// When the copy cannot be kept, or one waits already, neither copy here is touched: the next pass tries again.
    func testACopyThatCannotWaitLeavesThePieceAsItIs() async throws {
        let id = "p_" + String(repeating: "n", count: 32)
        let here = folder.appendingPathComponent("Elise.motiff.json")
        let mine = try marked(id, [0..<1920])
        try Data(mine.utf8).write(to: here)
        known(id, base: try projectFile(id: id))
        XCTAssertTrue(FileManager.default.createFile(atPath: WaitingCopies.folder(for: records).path, contents: Data()))
        try answersWithALaterBuild(id)

        let outcome = await sync().run()

        XCTAssertFalse(outcome.changed)
        XCTAssertEqual(try String(contentsOf: here, encoding: .utf8), mine)
        XCTAssertEqual(ProjectFiles.list(in: folder).count, 1)
        XCTAssertEqual(SyncRecords.load(from: records)[id]?.etag, "\"e1\"", "still to be resolved")
    }

    func testAWaitingCopyIsNeverWrittenOverAndKeepsWhenItWasSaved() throws {
        let id = "p_" + String(repeating: "w", count: 32)
        let saved = Date(timeIntervalSince1970: 1_800_000_000)

        XCTAssertTrue(waiting.keep("first", saved: saved, base: "base", for: id))
        XCTAssertFalse(waiting.keep("second", saved: Date(), base: nil, for: id))

        let file = WaitingCopies.folder(for: records).appendingPathComponent(ProjectFiles.safe(id) + ".json")
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "first")
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date, saved)
    }
}
