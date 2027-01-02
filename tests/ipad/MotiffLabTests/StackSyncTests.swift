import XCTest

@testable import MotiffLab

/// One stack on all the musician's iPads (0054; behavior.md, part 11, and check М1), without the screens: two libraries, each
/// with its stack, and the API's one file as StubAPI holds it. music-core makes the two stacks one.
@MainActor
final class StackSyncTests: XCTestCase {
    /// An iPad: its library's folder, its stack and its clock.
    @MainActor
    private final class IPad {
        let folder: URL
        let library: LibraryModel
        let stack: LibraryStack
        let clock: Clock

        /// How far this iPad's clock is off, in milliseconds.
        final class Clock { var off: Int64 = 0 }

        init(_ name: String, in root: URL, now: @escaping () -> Int64) async throws {
            let folder = root.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            self.folder = folder
            library = LibraryModel(language: "en", folder: { folder }, defaults: try XCTUnwrap(UserDefaults(suiteName: "StackSyncTests-\(name)")))
            let clock = Clock()
            self.clock = clock
            stack = LibraryStack(library: library, folder: { folder }, clock: { now() + clock.off })
            await library.reload()
        }

        func add(_ titles: String) async throws {
            for title in titles { try KitPiece.file(String(title), id: "p_" + title.lowercased(), in: folder) }
            await library.reload()
        }

        func entry(_ title: Character) -> LibraryEntry { library.entries.first { $0.title == String(title) }! }
        func put(_ titles: String) { stack.put(titles.map(entry)) }
        func remove(_ titles: String) { stack.remove(titles.map(entry)) }
        var shown: String { stack.rows.map(\.title).joined() }
    }

    /// The stack as the sync writes it; `meanwhile` is what the musician does while a save is on its way.
    private final class Store: SharedStackStore {
        let stack: LibraryStack
        let meanwhile: () -> Void

        init(_ stack: LibraryStack, _ meanwhile: @escaping () -> Void) { (self.stack, self.meanwhile) = (stack, meanwhile) }

        func current(in folder: URL) -> StackCopy? { stack.current(in: folder) }
        func keep(_ shared: SharedStack, _ online: StackOnline, over copy: StackCopy, in folder: URL) -> Bool {
            stack.keep(shared, online, over: copy, in: folder)
        }
        func saved(_ shared: SharedStack, as account: String?, in folder: URL) {
            meanwhile()
            stack.saved(shared, as: account, in: folder)
        }
    }

    private var root: URL!
    private var account: Account!
    private var one: IPad!
    private var two: IPad!
    /// The file online, its version and how often it was saved.
    private var online: String?
    private var saves = 0
    /// The time by the server's clock: each step of a test is a minute after the one before.
    private var now: Int64 = 1_798_884_000_000

    override func setUp() async throws {
        StubAPI.reset()
        root = FileManager.default.temporaryDirectory.appendingPathComponent("StackSyncTests-\(UUID().uuidString)")
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "StackSyncTests"))
        defaults.removePersistentDomain(forName: "StackSyncTests")
        account = Account(options: try XCTUnwrap(AccountOptions.load()), defaults: defaults)
        one = try await IPad("one", in: root) { [unowned self] in tick() }
        two = try await IPad("two", in: root) { [unowned self] in tick() }
        for ipad in [one!, two!] { try await ipad.add("ABCD") }
    }

    override func tearDown() async throws {
        (one, two) = (nil, nil)
        try? FileManager.default.removeItem(at: root)
        StubAPI.reset()
    }

    private func tick() -> Int64 {
        now += 60_000
        return now
    }

    private func url() throws -> String { try XCTUnwrap(account.request(path: "stack", token: "t")?.url?.absoluteString) }

    /// The server as it is now; a save is answered `put`, and `dated` is false for answers that do not say when they came.
    private func serve(put: Int = 204, dated: Bool = true) throws {
        let date = DateFormatter()
        date.locale = Locale(identifier: "en_US_POSIX")
        date.timeZone = TimeZone(identifier: "GMT")
        date.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        var answered = ["ETag": "\"\(saves)\""]
        if dated { answered["Date"] = date.string(from: Date(timeIntervalSince1970: TimeInterval(now / 1000))) }
        StubAPI.reset([
            try url(): StubAPI.Answer(status: online == nil ? 404 : 200, body: Data((online ?? "").utf8), headers: answered),
            "PUT " + (try url()): StubAPI.Answer(status: put, body: Data(), headers: ["ETag": "\"\(saves + 1)\""]),
        ])
    }

    /// One sync of the iPad's stack, and what it sent kept online.
    private func sync(_ ipad: IPad, as player: String = "player", put: Int = 204, dated: Bool = true, meanwhile: @escaping () -> Void = {}) async throws {
        try serve(put: put, dated: dated)
        let account = account!
        let api = OnlineProjects(session: StubAPI.session(), request: { path in await account.request(path: path, token: "t") })
        let time = now + ipad.clock.off
        await StackSync(online: api, store: Store(ipad.stack, meanwhile), folder: ipad.folder, account: player, clock: { time }).run()
        XCTAssertTrue(StubAPI.requests.filter { $0.httpMethod != "PUT" }.allSatisfy { $0.cachePolicy == .reloadIgnoringLocalCacheData }, "the file as it is now")
        guard put == 204, let sent = Array(zip(StubAPI.requests, StubAPI.bodies)).last(where: { $0.0.httpMethod == "PUT" }) else { return }
        XCTAssertEqual(sent.0.value(forHTTPHeaderField: "If-Match"), online == nil ? nil : "\"\(saves)\"", "only over the copy it read")
        online = String(decoding: sent.1, as: UTF8.self)
        saves += 1
    }

    /// Both sync until both have all: the same stack, and nothing more to send.
    private func settle(_ expected: String, line: UInt = #line) async throws {
        for ipad in [one!, two!, one!] { try await sync(ipad) }
        XCTAssertEqual(one.shown, expected, line: line)
        XCTAssertEqual(two.shown, expected, line: line)
        let before = saves
        for ipad in [one!, two!] { try await sync(ipad) }
        XCTAssertEqual(saves, before, "nothing changed since", line: line)
        XCTAssertFalse(one.stack.isUnsent || two.stack.isUnsent, line: line)
    }

    func testAPiecePutOnOneIPadComesToTheOtherAtItsPlace() async throws {
        one.put("AB")
        XCTAssertTrue(one.stack.isUnsent)
        try await settle("AB")
        one.put("C")
        one.stack.move(one.entry("C"), before: one.entry("B"))
        try await settle("ACB")
    }

    /// М1: both without a network, one puts a piece, the other takes one off.
    func testBothIPadsChangesMadeOfflineCount() async throws {
        one.put("ABC")
        try await settle("ABC")
        one.put("D")
        two.remove("B")
        try await settle("ACD")
    }

    func testTwoStacksThatNeverMetAreUnitedAndNothingIsLost() async throws {
        one.put("AB")
        two.put("CB")
        two.remove("B")
        two.put("D")
        try await settle("ABCD")
    }

    /// The first save here did not go through, and the other iPad's did: the two stacks still meet for the first time.
    func testAFirstSaveRefusedLeavesTheStacksToBeUnited() async throws {
        two.put("B")
        one.put("AB")
        one.remove("B")
        try await sync(one, put: 412)
        try await sync(two)
        try await settle("BA")
    }

    /// «Убрать все» takes off what was seen: not the piece the other iPad put meanwhile, nor the one that is not here.
    func testClearedHereThePiecesNotSeenHereStay() async throws {
        try await one.add("E")
        one.put("ABE")
        for ipad in [one!, two!, one!] { try await sync(ipad) }
        XCTAssertEqual(two.shown, "AB", "E is on the other iPad only")
        one.put("C")
        two.stack.clear()
        for ipad in [one!, two!, one!] { try await sync(ipad) }
        XCTAssertEqual(one.shown, "EC")
        XCTAssertEqual(two.shown, "C")

        try await two.add("E")
        XCTAssertEqual(two.shown, "EC", "it comes to its place")
    }

    /// A piece deleted from this iPad's library is not taken off the other's stack.
    func testAPieceDeletedHereStaysOnTheOthersStackAtItsPlace() async throws {
        one.put("ABC")
        try await settle("ABC")
        try FileManager.default.removeItem(at: two.entry("B").url)
        await two.library.reload()
        XCTAssertEqual(two.shown, "AC")
        two.stack.move(two.entry("C"), before: two.entry("A"))
        for ipad in [two!, one!] { try await sync(ipad) }
        XCTAssertEqual(two.shown, "CA")
        XCTAssertEqual(one.shown, "CAB")
    }

    func testAClockYearsBehindDoesNotUndoWhatItsIPadDid() async throws {
        two.clock.off = -100_000_000_000
        one.put("AB")
        try await settle("AB")
        two.remove("A")
        two.put("C")
        try await settle("BC")
    }

    /// The first save goes by the server's clock too, though nothing was online before it.
    func testAFirstSaveByAClockAheadLetsItsPiecesBeTakenOff() async throws {
        one.clock.off = 31_536_000_000
        one.put("AB")
        for ipad in [one!, two!] { try await sync(ipad) }
        two.remove("A")
        try await settle("B")
    }

    func testAFirstStackIsNotSentWhileTheServersTimeIsUnknown() async throws {
        one.put("AB")
        try await sync(one, dated: false)
        XCTAssertNil(online)
        XCTAssertTrue(one.stack.isUnsent)
        try await settle("AB")
    }

    func testAChangeMadeWhileTheFirstSaveIsOnItsWayStands() async throws {
        one.put("ABC")
        try await sync(one, meanwhile: { [one] in
            one!.remove("B")
            one!.stack.move(one!.entry("C"), before: one!.entry("A"))
        })
        XCTAssertEqual(one.shown, "CA")
        XCTAssertTrue(one.stack.isUnsent, "what was sent had B")
        try await settle("CA")
    }

    /// The other iPad saved between the read and the save (412): the change stays here and goes with the next sync.
    func testASaveRefusedIsMadeAgain() async throws {
        one.put("AB")
        try await settle("AB")
        two.put("C")
        try await sync(two, put: 412)
        XCTAssertEqual(StubAPI.requests.filter { $0.httpMethod == "PUT" }.count, 3, "read and sent again, and not without end")
        XCTAssertTrue(two.stack.isUnsent)
        try await settle("ABC")
    }

    /// Everything erased from another iPad: the stack stays here and is sent again only once it changes.
    func testAStackErasedOnlineStaysHereAndIsNotSentUntilItChanges() async throws {
        one.put("AB")
        try await settle("AB")
        (online, saves) = (nil, 0)
        try await sync(one)
        XCTAssertNil(online)
        XCTAssertEqual(one.shown, "AB")
        one.put("C")
        try await sync(one)
        XCTAssertNotNil(online)
        try await settle("ABC")
    }

    func testAnotherAccountsStackIsUnitedWithTheOneHere() async throws {
        one.put("AB")
        try await sync(one)
        two.put("C")
        (online, saves) = (nil, 0)
        try await sync(two, as: "other")
        try await sync(one, as: "other")
        XCTAssertEqual(one.shown, "CAB")
    }

    func testALaterBuildsStackOnlineIsLeftAlone() async throws {
        one.put("A")
        online = #"{"format":"motiff-lab-stack","version":2,"minReader":2,"pieces":[]}"#
        try await sync(one)
        XCTAssertEqual(saves, 0)
        XCTAssertEqual(one.shown, "A")
    }

    /// The stack a build before wrote, with no times, is read; changed here while the sync runs, it is not written over.
    func testAnEarlierBuildsStackIsReadAndAChangeMadeMeanwhileStays() async throws {
        let file = one.folder.appendingPathComponent(".Stack.json")
        try Data(#"{"pieces":[{"id":"p_a","file":"A.motiff.json"},{"id":"p_b","file":"B.motiff.json"}],"playlist":"list_1"}"#.utf8).write(to: file)
        let folder = one.folder
        let stack = LibraryStack(library: one.library, folder: { folder })
        await one.library.reload()
        let copy = try XCTUnwrap(stack.current(in: folder))
        XCTAssertEqual(copy.stack.pieces.map(\.id), ["p_a", "p_b"])
        stack.put([one.entry("C")])
        XCTAssertFalse(stack.keep(SharedStack(), StackOnline(), over: copy, in: folder), "changed since it was read")
        XCTAssertEqual(try JSONDecoder().decode(PieceStack.self, from: Data(contentsOf: file)).ids, ["p_a", "p_b", "p_c"])
    }
}
