import XCTest
@testable import MotiffLab

/// A package made from one library and put into another (decision record 0051; the brief 4.1.23 to 4.1.25): the pieces, their
/// recordings and the playlist come, what is here stays as it is with the sender's marks beside, and all of it is taken back.
@MainActor
final class PackageLibraryTests: OwnLibraryTestCase {
    /// The sender's pieces, and where their sounds and the package lie.
    private var sender: URL!
    private var package: URL { sender.appendingPathComponent("package") }
    private var sound: URL { sender.appendingPathComponent("Concert.m4a") }
    private var arrivals: PackageArrivals {
        PackageArrivals(library: library, sounds: folder.appendingPathComponent("sounds"), records: folder.appendingPathComponent("sync.json"))
    }

    override func setUp() async throws {
        try await super.setUp()
        sender = FileManager.default.temporaryDirectory.appendingPathComponent("sender-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: sender, withIntermediateDirectories: true)
        try Data((0..<50_000).map { UInt8(truncatingIfNeeded: $0 * 7) }).write(to: sound)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: sender)
        try await super.tearDown()
    }

    /// The kit's piece at the sender's, with phrases of theirs and a recording kept beside it.
    private func sent(_ title: String = "Elise", id: String = "p_sent") async throws -> PackageItem {
        let sounds = sender.appendingPathComponent("sounds")
        let file = try KitPiece.file(title, id: id, in: sender)
        let data = try Data(contentsOf: file)
        let opened = await MusicCore.run { facadeObject(MusicCore.open(fileName: file.lastPathComponent, data: data)) }
        let piece = try XCTUnwrap((opened?["piece"] as? NSNumber)?.int32Value)
        await MusicCore.run { KitPiece.markPhrases(of: piece) }
        _ = try await OriginalSounds.add(sound, to: piece, project: id, now: "2026-12-01T09:00:00Z", in: sounds).get()
        try await ProjectFiles.save(piece: piece, to: file)
        _ = await MusicCore.run { MusicCore.close(piece: piece) }
        let read = await PieceSummary.read(file)
        let summary = try XCTUnwrap(read)
        return try XCTUnwrap(PackageItem(file, summary, sounds: sounds, links: sender))
    }

    @discardableResult
    private func make(_ items: [PackageItem], recordings: Bool = true, playlist: String? = nil) async throws -> PackageMade {
        let choice = PackageChoice(receiver: .another(marks: true, signature: "Ирина Смирнова"), recordings: recordings)
        return try await PackageSending.make(items, choice, playlist: playlist, at: package, app: "1.39").get()
    }

    private func add(copies: Bool = false) async throws -> PackageAdded {
        let contents = try await arrivals.contents(of: package).get()
        return try await arrivals.add(package, contents, copies: copies).get()
    }

    private func layers(_ file: URL) throws -> Int {
        let project = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any]
        let workspace = project?["workspace"] as? [String: Any]
        return (workspace?["received"] as? [Any])?.count ?? 0
    }

    func testAPlaylistComesInTheSendersOrderWithItsRecordingsAndIsTakenBack() async throws {
        await library.reload()
        let made = try await make([sent("Zeta", id: "p_z"), sent("Alpha", id: "p_a")], playlist: "Концерт")
        XCTAssertEqual(made.contents.files.count, 1, "the same recording goes once")
        XCTAssertEqual(made.without, [])

        let added = try await add()

        XCTAssertEqual(added.pieces.map(\.title), ["Zeta", "Alpha"])
        XCTAssertEqual(added.pieces.map(\.isNew), [true, true])
        XCTAssertEqual(library.shelfPlaylists.map(\.pieces), [added.pieces.map(\.id)])
        XCTAssertEqual(library.shelfPlaylists.first?.name, "Концерт")
        XCTAssertEqual(try layers(added.pieces[0].file), 1)
        let kept = try XCTUnwrap(OriginalSounds.ids(project: added.pieces[0].id, in: arrivals.sounds).first)
        let here = try XCTUnwrap(OriginalSounds.file(project: added.pieces[0].id, original: kept, in: arrivals.sounds))
        XCTAssertEqual(try Data(contentsOf: here), try Data(contentsOf: sound))

        await arrivals.takeBack(added)

        XCTAssertEqual(library.entries.count, 0)
        XCTAssertEqual(library.shelfPlaylists.count, 0)
        XCTAssertEqual(OriginalSounds.ids(project: added.pieces[0].id, in: arrivals.sounds), [])
        XCTAssertEqual(SyncRecords.load(from: arrivals.records)[added.pieces[0].id]?.deletedHere, true)
    }

    func testAPieceThatIsHereTakesTheMarksBesideAndGivesThemBack() async throws {
        let mine = try KitPiece.file("Моя Элиза", id: "p_mine", in: folder)
        await library.reload()
        try await make([sent()])

        let added = try await add()

        XCTAssertEqual(added.pieces.map(\.file.lastPathComponent), [mine.lastPathComponent])
        XCTAssertEqual(added.pieces.map(\.isNew), [false])
        XCTAssertEqual(library.entries.map(\.title), ["Моя Элиза"])
        XCTAssertEqual(try layers(mine), 1)

        await arrivals.takeBack(added)

        XCTAssertEqual(try layers(mine), 0)
        XCTAssertEqual(library.entries.map(\.title), ["Моя Элиза"])
    }

    func testCopiesStandBesideThePieceThatIsHere() async throws {
        try KitPiece.file("Моя Элиза", id: "p_mine", in: folder)
        await library.reload()
        try await make([sent()])

        let added = try await add(copies: true)

        XCTAssertEqual(added.pieces.map(\.isNew), [true])
        XCTAssertEqual(library.entries.count, 2)
    }

    func testAPlaylistWhoseNameIsTakenIsNumberedAndTheSameOneIsNotMadeAgain() async throws {
        await library.reload()
        _ = await library.createPlaylist("Концерт")
        try await make([sent()], playlist: "Концерт")

        let first = try await add()
        XCTAssertEqual(library.shelfPlaylists.map(\.name), ["Концерт", "Концерт 2"])
        XCTAssertTrue(first.isPlaylistNew)
    }

    func testAPackageThatIsStoppedChangesNothing() async throws {
        await library.reload()
        try await make([sent()])
        let contents = try await arrivals.contents(of: package).get()
        let arrivals = arrivals
        let package = package

        let adding = Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            return await arrivals.add(package, contents)
        }

        let stopped = await adding.value
        XCTAssertEqual(stopped, .failure(.stopped))
        XCTAssertEqual(ProjectFiles.list(in: folder).count, 0)
    }

    func testWithoutRecordingsItTakesLessRoom() async throws {
        let item = try await sent()
        let whole = try await make([item]).contents
        XCTAssertEqual(whole.room(), 50_000)
        XCTAssertEqual(whole.room(leaving: whole.recordings), 0)

        let notes = try await make([item], recordings: false).contents
        XCTAssertEqual(notes.files, [])
    }

    func testMyOwnFilesComeToThePieceThatMissesThem() async throws {
        let item = try await sent(id: "p_same")
        let saved = folder.appendingPathComponent(item.file.lastPathComponent)
        try FileManager.default.copyItem(at: item.file, to: saved)
        await library.reload()
        _ = try await PackageSending.make([item], PackageChoice(receiver: .ownFiles), at: package, app: "1.39").get()

        let contents = try await arrivals.contents(of: package).get()
        XCTAssertEqual(contents.fills, ["p_same"])
        let added = try await arrivals.add(package, contents).get()

        XCTAssertEqual(added.pieces.map(\.isNew), [false])
        XCTAssertEqual(OriginalSounds.ids(project: "p_same", in: arrivals.sounds).count, 1)
        XCTAssertEqual(try Data(contentsOf: saved), try Data(contentsOf: item.file), "the project file itself does not change")
    }

    func testAPieceWithoutNotesGoesWithItsPdfWhateverIsChosen() throws {
        let answer = #"{"project": {"id": "p_1", "hasNotes": false, "document": true, "originals": [{"id": "src_pdf", "kind": "pdf", "fileName": "a.pdf", "inFile": true, "bytes": 10}]}}"#
        let summary = try XCTUnwrap(PieceSummary(answer: answer))
        let item = try XCTUnwrap(PackageItem(sender, summary))
        let choice = PackageChoice(receiver: .another(marks: false, signature: ""), pdf: false)

        XCTAssertEqual(item.going(choice).map(\.original), ["src_pdf"])
    }
}
