import XCTest

@testable import MotiffLab

/// The stack over a real library (`LibraryStack`; brief 4.1.22; behavior.md, part 11): kept on this iPad and nowhere else,
/// never lost to a playlist that takes its place, and each step taken back.
@MainActor
final class LibraryStackTests: OwnLibraryTestCase {
    private var stack: LibraryStack!

    /// Four pieces, the last on no playlist, and «Concert» of the third and the first.
    override func setUp() async throws {
        try await super.setUp()
        for name in ["A", "B", "C", "D"] { try KitPiece.file(name, id: "p_" + name.lowercased(), in: folder) }
        await library.reload()
        _ = await library.createPlaylist("Concert", with: [entry("C").url, entry("A").url])
        stack = made()
        await library.reload()
    }

    override func tearDown() async throws {
        stack = nil
        try await super.tearDown()
    }

    private func made() -> LibraryStack {
        let folder = folder!
        return LibraryStack(library: library, folder: { folder })
    }

    private func entry(_ title: String) -> LibraryEntry { library.entries.first { $0.title == title }! }

    private func put(_ titles: String) { stack.put(titles.map { entry(String($0)) }) }

    private var shown: String { stack.rows.map(\.title).joined() }

    private func playlist(_ name: String) -> ShelfPlaylist? { library.shelfPlaylists.first { $0.name == name } }

    private var concert: ShelfPlaylist { playlist("Concert")! }

    private var today: String { LibraryStack.name(Date(), language: "en") }

    private var file: URL { folder.appendingPathComponent(".Stack.json") }

    private func step(_ edit: StackEdit) throws -> StackStep {
        guard case .done(let step) = edit else { XCTFail("not done: \(edit)"); throw CancellationError() }
        return step
    }

    func testTheStackIsKeptOnThisIPadInTheMusiciansOrder() async throws {
        put("AB")
        put("D")
        stack.move(entry("D"), before: entry("A"))
        XCTAssertEqual(shown, "DAB")

        let again = made()
        XCTAssertEqual(again.files, ["D", "A", "B"].map { entry($0).url }, "known before the library is read")
        XCTAssertTrue(again.holds(entry("A").url))
        XCTAssertFalse(again.holds(entry("C").url))
        let place = folder!
        let unread = LibraryStack(library: LibraryModel(language: "en", folder: { place }, defaults: .standard), folder: { place })
        let early = await unread.replace(with: concert)
        XCTAssertEqual(early, .unchanged, "a stack not shown yet is not replaced unsaved")
        await library.reload()
        XCTAssertEqual(again.rows.map(\.title).joined(), "DAB")
        XCTAssertEqual(library.shelfPlaylists.map(\.name), ["Concert"], "nothing goes to the playlists by itself")
    }

    func testAPieceTakenOffAndAllOfThemComeBack() async throws {
        put("ABC")
        let one = try step(stack.remove([entry("B")]))
        XCTAssertEqual(shown, "AC")
        let done = await stack.undo(one)
        XCTAssertTrue(done)
        XCTAssertEqual(shown, "ABC")

        let all = try step(stack.clear())
        XCTAssertEqual(shown, "")
        put("D")
        await stack.undo(all)
        XCTAssertEqual(shown, "ABCD", "what was put meanwhile stays")
        XCTAssertEqual(stack.put([entry("A")]), .unchanged)
    }

    /// E-title-2, E-stack-14: «Вернуть пьесы» stands after the list is closed and when another iPad's piece comes, until the
    /// musician changes the stack; «Отменить» of a stack replaced goes with the list, as it is a playlist already.
    func testAStackClearedIsBroughtBackUntilTheMusicianChangesIt() async throws {
        put("AB")
        XCTAssertNil(stack.back)
        stack.clear()
        stack.settle()
        var copy = try XCTUnwrap(stack.current(in: folder))
        XCTAssertTrue(stack.keep(SharedStack(pieces: [.init(id: "p_d", at: 9)], removed: copy.stack.removed), StackOnline(met: true), over: copy, in: folder))
        XCTAssertEqual(shown, "D")
        XCTAssertEqual(stack.back?.cleared, true)
        let done = await stack.undo(try XCTUnwrap(stack.back))
        XCTAssertTrue(done)
        XCTAssertEqual(Set(shown), ["A", "B", "D"])
        XCTAssertNil(stack.back)

        stack.clear()
        put("C")
        XCTAssertNil(stack.back, "the musician went on")
        _ = await stack.replace(with: concert)
        XCTAssertEqual(stack.back?.cleared, false)
        stack.settle()
        XCTAssertNil(stack.back, "the list, closed or opened anew, has «Очистить» again")
        copy = try XCTUnwrap(stack.current(in: folder))
        XCTAssertEqual(copy.stack.pieces.map(\.id), ["p_c", "p_a"])
    }

    /// «Отменить» of a notice older than the clearing does not lose what the clearing took.
    func testAnOlderStepTakenBackLeavesTheWayBackOfTheClearing() async throws {
        put("D")
        let joined = try step(stack.join(with: concert))
        let cleared = try step(stack.clear())
        let old = await stack.undo(joined)
        XCTAssertTrue(old)
        XCTAssertEqual([shown, stack.back?.before.ids.joined()], ["", "p_dp_cp_a"])
        let last = await stack.undo(cleared)
        XCTAssertTrue(last)
        XCTAssertEqual(shown, "DCA")
        XCTAssertNil(stack.back)
    }

    func testAnUnsavedStackBecomesAPlaylistBeforeItIsReplaced() async throws {
        put("BDA")
        XCTAssertEqual(stack.offer(concert), .choice(StackChoice(count: 3, kept: nil, name: today, adds: 1, already: 1)))

        let step = try step(await stack.replace(with: concert, keepingAs: today))
        XCTAssertEqual(shown, "CA")
        XCTAssertEqual(stack.keeping, .saved(concert))
        XCTAssertEqual(playlist(today)?.pieces, ["p_b", "p_d", "p_a"], "every piece, in the same order")

        await stack.undo(step)
        XCTAssertEqual(shown, "BDA")
        XCTAssertNil(playlist(today))
        XCTAssertEqual(stack.keeping, .nowhere)
    }

    /// The app ended after the playlist was made and before the stack was written: the stack is still there, and the
    /// replacement asked again makes no second playlist.
    func testAReplacementCutShortLosesNothing() async throws {
        put("BD")
        _ = await library.createPlaylist(today, with: [entry("B").url, entry("D").url])
        stack = made()
        await library.reload()
        XCTAssertEqual(shown, "BD")
        XCTAssertEqual(stack.offer(concert), .choice(StackChoice(count: 2, kept: today, name: today + " (2)", adds: 2, already: 0)))
        _ = await stack.replace(with: concert)
        XCTAssertEqual(shown, "CA")
        XCTAssertEqual(library.shelfPlaylists.map(\.name), ["Concert", today])
    }

    /// «Отменить» after other changes: the playlist made of the stack goes only when the stack is back as it was.
    func testAStepTakenBackLateDeletesNoOnlyCopy() async throws {
        put("AB")
        let saved = try step(await stack.save())
        _ = await stack.replace(with: concert)
        await stack.undo(saved)
        XCTAssertEqual(shown, "CA")
        XCTAssertEqual(playlist(today)?.pieces, ["p_a", "p_b"])

        stack.clear()
        put("DB")
        let replaced = try step(await stack.replace(with: concert))
        stack.remove([entry("C"), entry("A")])
        put("BD")
        await stack.undo(replaced)
        XCTAssertEqual(shown, "BD")
        XCTAssertEqual(playlist(today + " (2)")?.pieces, ["p_d", "p_b"], "its order is kept nowhere else")
    }

    func testAPieceThatCannotBeReadNowIsStillOnTheStack() async throws {
        _ = await library.createPlaylist("Only B", with: [entry("B").url])
        put("BD")
        let unread = entry("D").url
        let data = try Data(contentsOf: unread)
        try Data("x".utf8).write(to: unread)
        await library.reload()
        let line = try XCTUnwrap(stack.rows.last)
        XCTAssertNil(line.project)
        XCTAssertTrue(stack.holds(line))
        XCTAssertEqual(stack.put([line]), .unchanged)
        _ = try step(await stack.replace(with: concert))
        XCTAssertEqual(playlist(today)?.pieces, ["p_b", "p_d"], "«Only B» is not this stack")

        stack.clear()
        try data.write(to: unread)
        await library.reload()
        put("BD")
        try Data("x".utf8).write(to: unread)
        await library.reload()
        let off = try XCTUnwrap(stack.rows.last)
        stack.move(off, before: entry("B"))
        XCTAssertEqual(stack.stack.ids, ["p_d", "p_b"])
        stack.remove([off])
        XCTAssertEqual(stack.stack.ids, ["p_b"])
    }

    func testAStackSavedButNotWrittenLeavesNoPlaylist() async throws {
        put("AB")
        let core = library.playlistsRecord.core
        library.playlistsRecord.core = { [file] call, fields in
            if call == .playlistsCreate {
                try? FileManager.default.removeItem(at: file)
                try? FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
            }
            return await core(call, fields)
        }
        let edit = await stack.save()
        XCTAssertEqual(edit, .failed)
        XCTAssertEqual(library.shelfPlaylists.map(\.name), ["Concert"])
    }

    /// The environment is another and the library has not read its folder yet: Main's pieces say nothing of Test's stack.
    func testTheOtherEnvironmentsStackWaitsForItsOwnPieces() async throws {
        put("AB")
        let main = folder!
        let test = main.appendingPathComponent("Test")
        try FileManager.default.createDirectory(at: test, withIntermediateDirectories: true)
        var now = main
        stack = LibraryStack(library: library, folder: { now })
        XCTAssertTrue(PieceStackFile(folder: test).write(.init(stack: PieceStack.of("list_x", [PieceStack.Item(id: "p_y", file: "Y.motiff.json")]))))
        now = test
        await library.reloadPlaylists()
        XCTAssertEqual(shown, "")
        let edit = await stack.replace(with: concert)
        XCTAssertEqual(edit, .unchanged)
        XCTAssertEqual(PieceStackFile(folder: test).read()?.stack.ids, ["p_y"])
        now = main
        await library.reloadPlaylists()
        XCTAssertEqual(shown, "AB")
    }

    func testAStackThatCannotBeSavedIsNotReplaced() async throws {
        put("BD")
        let other = concert
        try Data("not playlists".utf8).write(to: folder.appendingPathComponent("Playlists.json"))
        await library.reloadPlaylists()
        let edit = await stack.replace(with: other)
        XCTAssertEqual(edit, .failed)
        XCTAssertEqual(shown, "BD")
    }

    func testAPiecePutWhileTheStackIsReplacedStays() async throws {
        put("B")
        let core = library.playlistsRecord.core
        library.playlistsRecord.core = { [stack, piece = entry("D"), other = concert] call, fields in
            if call == .playlistsCreate {
                stack?.put([piece])
                let second = await stack?.replace(with: other)
                XCTAssertEqual(second, .unchanged, "a second touch while it runs")
            }
            return await core(call, fields)
        }
        let step = try step(await stack.replace(with: concert))
        XCTAssertEqual(shown, "CAD")
        XCTAssertEqual(playlist(today)?.pieces, ["p_b"])
        await stack.undo(step)
        XCTAssertEqual(shown, "BD")
    }

    func testJoinedWithAPlaylistNoPieceIsThereTwice() async throws {
        put("AB")
        let step = try step(stack.join(with: concert))
        XCTAssertEqual(shown, "ABC")
        XCTAssertEqual(stack.keeping, .nowhere)
        XCTAssertEqual(stack.join(with: concert), .unchanged, "all of it is there")
        await stack.undo(step)
        XCTAssertEqual(shown, "AB")
    }

    func testAnEmptyStackTakesAPlaylistAtOnce() async throws {
        XCTAssertEqual(stack.offer(concert), .atOnce)
        _ = await stack.replace(with: concert)
        XCTAssertEqual(shown, "CA")
        XCTAssertEqual(stack.offer(concert), .same)
        XCTAssertEqual(library.shelfPlaylists.count, 1, "nothing was there to save")
        XCTAssertEqual(stack.offer(ShelfPlaylist(id: "list_x", name: "Away", pieces: ["p_online"])), .nothing)
    }

    func testASavedStackThatDiffersUpdatesItsPlaylistOnlyWhenAsked() async throws {
        put("BD")
        _ = try step(await stack.save())
        XCTAssertEqual(stack.keeping, .saved(try XCTUnwrap(playlist(today))))
        put("A")
        let saved = try XCTUnwrap(playlist(today))
        XCTAssertEqual(saved.pieces, ["p_b", "p_d"])
        XCTAssertEqual(stack.keeping, .differs(from: saved))

        let step = try step(await stack.update())
        XCTAssertEqual(playlist(today)?.pieces, ["p_b", "p_d", "p_a"])
        XCTAssertEqual(stack.keeping, .saved(try XCTUnwrap(playlist(today))))
        await stack.undo(step)
        XCTAssertEqual(playlist(today)?.pieces, ["p_b", "p_d"])
        XCTAssertEqual(shown, "BDA")

        let again = try self.step(await stack.save())
        XCTAssertEqual(playlist(today + " (2)")?.pieces, ["p_b", "p_d", "p_a"], "«Сохранить новым»: a name of its own")
        await stack.undo(again)
        XCTAssertNil(playlist(today + " (2)"))
        XCTAssertEqual(stack.keeping, .differs(from: saved))
    }

    /// Its name typed after «Сохранить плейлистом», the playlist is the musician's: a step taken back leaves it.
    func testAPlaylistChangedSinceStays() async throws {
        put("BD")
        let step = try step(await stack.save())
        _ = await library.renamePlaylist(try XCTUnwrap(playlist(today)).id, to: "Lesson")
        await stack.undo(step)
        XCTAssertNotNil(playlist("Lesson"))
        XCTAssertEqual(stack.keeping, .nowhere)
    }

    func testAPieceDeletedLeavesTheStackAndTheStackStaysItsPlaylists() async throws {
        _ = await stack.replace(with: concert)
        await library.delete(entry("C").url)
        XCTAssertEqual(shown, "A")
        XCTAssertEqual(stack.keeping, .saved(concert))
        XCTAssertEqual(made().files.count, 1, "in its file too")
    }

    func testAFileThatIsNoStackIsPutAsideAndOneThatCannotBeReadIsLeft() async throws {
        try Data("{".utf8).write(to: file)
        stack = made()
        XCTAssertNotEqual(stack.put([entry("A")]), .failed)
        XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent(".Stack-damaged.json")), Data("{".utf8))

        try FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        stack = made()
        XCTAssertEqual(stack.put([entry("A")]), .failed)
        XCTAssertEqual(shown, "")
        try FileManager.default.removeItem(at: file)
        await library.reload()
        XCTAssertNotEqual(stack.put([entry("A")]), .failed, "read again with the library")
    }

    func testAStackClearedWithTheTestLibraryIsEmpty() async throws {
        put("AB")
        try FileManager.default.removeItem(at: file)
        await library.reload()
        XCTAssertEqual(shown, "")
    }

    func testTheNameIsTheDays() throws {
        let day = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 12)))
        XCTAssertEqual(LibraryStack.name(day, language: "ru"), "Стопка 30 декабря")
        XCTAssertEqual(LibraryStack.name(day, language: "en"), "Stack, December 30")
    }
}
