import XCTest
@testable import MotiffLab

/// One iPad and two accounts, one after the other (E-sync-8), against the API as StubAPI answers it: what this iPad knows
/// of one account's online copies is never taken for the other's, so nothing changed here is written over; and what
/// another device changed online, told before an account is deleted (`OnlineEdits`, E-account-9).
extension CloudSyncTests {
    private func pass(as account: String, playlists: FakePlaylists? = nil) -> CloudSync {
        var pass = sync()
        pass.account = account
        pass.playlists = playlists
        return pass
    }

    func off_testARecordOfAnotherAccountSaysOnlyWhatIsTrueForThisOne() {
        let record = SyncRecord(etag: "\"e1\"", savedAt: "t1", hash: "h", account: "anna")
        XCTAssertEqual(record.told(to: "anna", listed: true), record)
        XCTAssertEqual(record.told(to: nil, listed: true), record)
        XCTAssertNil(record.told(to: "boris", listed: true), "two copies never compared: merged, not fetched over")
        XCTAssertEqual(record.told(to: "boris", listed: false), SyncRecord(hash: "h", deletedOnline: true), "sent only once it changes")
        let before = SyncRecord(etag: "\"e1\"", savedAt: "t1", hash: "h")
        XCTAssertEqual(before.told(to: "boris", listed: true), before, "a build before kept no account")
        XCTAssertEqual(before.of("anna").account, "anna")
        XCTAssertEqual(record.of("boris").account, "anna")
    }

    /// Synced as Anna, changed and sent as Boris: back as Anna, her older copy does not take the piece.
    func off_testWhatWasChangedUnderAnotherAccountIsNotWrittenOverByTheFirstOnes() async throws {
        let id = "p_" + String(repeating: "u", count: 32)
        let file = folder.appendingPathComponent("Elise.motiff.json")
        let older = try projectFile(id: id)
        try Data(older.utf8).write(to: file)
        let online = try url("projects/" + id)
        let put = "PUT " + online
        StubAPI.reset(try listing(id, savedAt: "2020-01-01T09:00:00+00:00").merging([
            online: .init(status: 200, body: Data(older.utf8), headers: ["ETag": "\"a1\""]),
            put: .init(status: 204, body: Data(), headers: ["ETag": "\"a2\""]),
        ]) { first, _ in first })
        _ = await pass(as: "anna").run()
        XCTAssertEqual(SyncRecords.load(from: records)[id]?.account, "anna")

        StubAPI.reset([try url("projects"): .init(status: 200, body: Data("[]".utf8)), put: .init(status: 204, body: Data(), headers: ["ETag": "\"b1\""])])
        _ = await pass(as: "boris").run()
        XCTAssertFalse(StubAPI.requests.contains { $0.httpMethod == "PUT" }, "Anna's piece does not go to Boris by itself")
        try Data(try projectFile(id: id, tags: ["Changed since"]).utf8).write(to: file)
        _ = await pass(as: "boris").run()
        XCTAssertEqual(SyncRecords.load(from: records)[id]?.etag, "\"b1\"")
        XCTAssertEqual(SyncRecords.load(from: records)[id]?.account, "boris")

        StubAPI.reset(try listing(id, savedAt: "2020-01-02T09:00:00+00:00").merging([
            online: .init(status: 200, body: Data(older.utf8), headers: ["ETag": "\"a2\""]),
            put: .init(status: 204, body: Data(), headers: ["ETag": "\"a3\""]),
        ]) { first, _ in first })
        _ = await pass(as: "anna").run()

        var tags: [String] = []
        for entry in ProjectFiles.list(in: folder) { tags += await PieceSummary.read(entry.url)?.tags ?? [] }
        XCTAssertTrue(tags.contains("Changed since"), "\(tags)")
    }

    func off_testPlaylistsChangedUnderAnotherAccountAreMergedWithTheFirstOnes() async throws {
        let (older, bach) = try playlists("playlists.create", nil, ["name": "Бах", "pieces": ["p_a"]])
        let changed = try playlists("playlists.add", older, ["id": try XCTUnwrap(bach), "pieces": ["p_b"]]).file
        PlaylistsSyncRecord(etag: "\"b1\"", base: changed, account: "boris").save(for: records)
        StubAPI.reset(try onlinePlaylists(older, put: .init(status: 204, body: Data(), headers: ["ETag": "\"l3\""])))
        let here = FakePlaylists(changed)

        _ = await pass(as: "anna", playlists: here).run()

        let kept = await here.copy?.file
        XCTAssertEqual(Set(try XCTUnwrap(try shown(kept)["Бах"])), ["p_a", "p_b"])
        XCTAssertEqual(PlaylistsSyncRecord.load(for: records).account, "anna")
    }

    /// Only the pieces here that another device changed since: not one sent from here last, whose time online is not known
    /// yet, and none guessed when the API does not answer.
    func off_testThePiecesChangedByAnotherDeviceAreCounted() async throws {
        let ids = ["p_same", "p_changed", "p_sent", "p_away"]
        SyncRecords.save([
            "p_same": SyncRecord(etag: "\"1\"", savedAt: "t1", hash: "h"),
            "p_changed": SyncRecord(etag: "\"2\"", savedAt: "t1", hash: "h"),
            "p_sent": SyncRecord(etag: "\"3\"", hash: "h"),
        ], to: records)
        let list = ids.map { row($0, savedAt: $0 == "p_same" ? "t1" : "t2") }.joined(separator: ",")
        StubAPI.reset([
            try url("projects"): .init(status: 200, body: Data("[\(list)]".utf8)),
            try url("projects/p_sent"): .init(status: 200, body: Data("{}".utf8), headers: ["ETag": "\"3\""]),
        ])
        let edits = OnlineEdits(online: sync().online, recordsURL: records, account: "anna")
        let file = folder.appendingPathComponent("Any.motiff.json")
        let here = ["p_same": file, "p_changed": file, "p_sent": file]

        var count = await edits.notTaken(here: here)
        XCTAssertEqual(count, 1)
        StubAPI.answer([try url("projects/p_sent"): .init(status: 200, body: Data("{}".utf8), headers: ["ETag": "\"4\""])])
        count = await edits.notTaken(here: here)
        XCTAssertEqual(count, 2, "sent from here, then changed elsewhere")
        StubAPI.reset()
        count = await edits.notTaken(here: here)
        XCTAssertNil(count)
    }

    /// Downloaded with saving online off, so this iPad keeps no record of it: its copies are compared.
    func off_testAPieceDownloadedWithSavingOffCountsOnceItDiffersOnline() async throws {
        let id = "p_" + String(repeating: "v", count: 32)
        let file = folder.appendingPathComponent("Elise.motiff.json")
        try Data(try projectFile(id: id).utf8).write(to: file)
        let here = await CloudSync.onlineCopy(of: try Data(contentsOf: file))
        let edits = OnlineEdits(online: sync().online, recordsURL: records, account: "anna")
        StubAPI.reset(try listing(id, savedAt: "t1"))
        StubAPI.answer([try url("projects/" + id): .init(status: 200, body: Data(try XCTUnwrap(here).utf8), headers: ["ETag": "\"1\""])])
        var count = await edits.notTaken(here: [id: file])
        XCTAssertEqual(count, 0)

        let elsewhere = await CloudSync.onlineCopy(of: Data(try projectFile(id: id, tags: ["Elsewhere"]).utf8))
        StubAPI.answer([try url("projects/" + id): .init(status: 200, body: Data(try XCTUnwrap(elsewhere).utf8), headers: ["ETag": "\"2\""])])
        count = await edits.notTaken(here: [id: file])
        XCTAssertEqual(count, 1)
        StubAPI.answer([try url("projects/" + id): .init(status: 503, body: Data())])
        count = await edits.notTaken(here: [id: file])
        XCTAssertNil(count, "not known, so not promised")
    }
}
