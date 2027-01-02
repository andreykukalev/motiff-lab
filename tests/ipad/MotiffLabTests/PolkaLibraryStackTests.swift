import SwiftUI
import XCTest

@testable import MotiffLab

/// The stack in the library (instruction of 30 December, part 11; canvas SP-03, SP-04, B-100): its section, the sign of a row, «Сделать
/// стопкой» and what is told with «Отменить», over a real library.
@MainActor
final class PolkaLibraryStackTests: OwnLibraryTestCase {
    private var stack: LibraryStack!
    private var browser: PolkaLibraryBrowser!
    private var told: [PolkaLibraryNotice.What] = []

    /// Four pieces, and «Concert» of the third and the first.
    override func setUp() async throws {
        try await super.setUp()
        told = []
        for name in ["Aria", "Ballade", "Canon", "Dance"] { try KitPiece.file(name, id: "p_" + name.prefix(1).lowercased(), in: folder) }
        await library.reload()
        _ = await library.createPlaylist("Concert", with: [entry("C").url, entry("A").url])
        await library.reload()
        let folder = folder!
        stack = LibraryStack(library: library, folder: { folder })
        browser = PolkaLibraryBrowser(library: library, defaults: try XCTUnwrap(UserDefaults(suiteName: "PolkaLibraryStackTests.browser")))
    }

    override func tearDown() async throws {
        browser = nil
        stack = nil
        try await super.tearDown()
    }

    private func entry(_ initial: String) -> LibraryEntry { library.entries.first { $0.title.hasPrefix(initial) }! }

    private var onStack: String { stack.rows.map { String($0.title.prefix(1)) }.joined() }

    private var listed: String { browser.list.groups.flatMap(\.pieces).map { String($0.title.prefix(1)) }.joined() }

    private var concert: ShelfPlaylist { library.shelfPlaylists.first { $0.name == "Concert" }! }

    private var toStack: PolkaLibraryToStack { PolkaLibraryToStack(stack: stack, text: UIText.of("en")) { [weak self] in self?.told.append($0) } }

    private func until(_ what: String, _ holds: () -> Bool) async throws {
        for _ in 0..<100 where !holds() { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(holds(), what)
    }

    func testTheSignPutsAtTheEndAndTakesOff() {
        for piece in ["B", "A", "C"] { toStack.sign(of: entry(piece)).toggle() }
        XCTAssertEqual(onStack, "BAC")
        XCTAssertTrue(toStack.sign(of: entry("A")).held)
        toStack.sign(of: entry("B")).toggle()
        XCTAssertEqual(onStack, "AC")
        toStack.sign(of: entry("B")).toggle()
        XCTAssertEqual(onStack, "ACB")
        XCTAssertEqual(told, [], "the sign says it all")
        XCTAssertFalse(toStack.sign(of: LibraryEntry(url: folder, title: "", composer: nil, tags: [], modified: .now)).able, "a file that cannot be read")
    }

    func testTheSectionShowsTheStackAndTypingFindsAllThePieces() async throws {
        library.query.tag = "none"
        browser.showStack()
        XCTAssertTrue(browser.stackShown)
        XCTAssertTrue(browser.searches)
        XCTAssertFalse(browser.listsPieces)
        XCTAssertFalse(browser.allShown)
        XCTAssertFalse(library.query.narrows, "what narrowed the pieces is not the stack's")
        library.query.search = "da"
        browser.searched()
        XCTAssertFalse(browser.stackShown)
        let first = await browser.firstFound()
        XCTAssertEqual(first?.title, "Dance", "Enter opens it")
        browser.choose(true)
        let whileChoosing = await browser.firstFound()
        XCTAssertNil(whileChoosing)
    }

    func testAPlaylistIsListedInItsOwnOrderUntilAnotherIsChosen() async throws {
        browser.showPlaylist("Concert")
        XCTAssertEqual(library.query.order, .own)
        XCTAssertEqual(browser.shownPlaylist?.id, concert.id)
        try await until("the playlist's order") { listed == "CA" }
        library.query.order = .title
        try await until("by title") { listed == "AC" }
        browser.showAll()
        XCTAssertEqual(library.query.order, .title)
        browser.showPlaylist("Concert")
        XCTAssertEqual(library.query.order, .own, "each playlist opens in its order")
    }

    func testAReplacedStackIsToldWithItsPlaylistAndTakenBack() async throws {
        stack.put([entry("D"), entry("B")])
        guard case .choice(let choice) = stack.offer(concert) else { return XCTFail("no choice") }
        toStack.replace(with: concert, keepingAs: choice.name)
        try await until("told") { !told.isEmpty }
        XCTAssertEqual(onStack, "CA")
        let kept = try XCTUnwrap(library.shelfPlaylists.first { $0.name == choice.name })
        XCTAssertEqual(kept.pieces, ["p_d", "p_b"], "the one before, whole and in its order")
        let notice = PolkaLibraryNotice(try XCTUnwrap(told.first), UIText.of("en"))
        XCTAssertEqual(notice.told.words, "The stack is replaced. The one before is in the playlist “\(choice.name)”.")
        guard case .stack(let step)? = notice.undo else { return XCTFail("no way back") }
        let telling = PolkaLibraryTelling()
        telling.takeBack(.stack(step), labels: LabelCatalogue(library: library), library: library, stack: stack)
        try await until("taken back") { telling.notice != nil }
        XCTAssertEqual(telling.notice?.text, "The stack is as before")
        XCTAssertEqual(onStack, "DB")
        XCTAssertFalse(library.shelfPlaylists.contains { $0.id == kept.id })
    }

    func testJoinedAndPutSeveralAreToldByHowManyCame() {
        stack.put([entry("A")])
        toStack.join(with: concert)
        XCTAssertEqual(onStack, "AC")
        toStack.put([entry("D"), entry("A"), entry("B")])
        XCTAssertEqual(onStack, "ACDB")
        toStack.put([entry("D")])
        let text = UIText.of("en")
        XCTAssertEqual(told.map { PolkaLibraryNotice($0, text).told.words },
                       ["Added to the stack: 1 piece", "Added to the stack: 2 pieces", "They are all on the stack already"])
        XCTAssertEqual(told.map { PolkaLibraryNotice($0, text).undo?.title }, ["polkaStack.undo", "polkaStack.undo", nil])
    }

    /// A piece of the playlist saved online only is on the stack unseen, and is not counted before the touch or after.
    func testAPieceThatIsNotHereIsNotCounted() {
        stack.put([entry("A")])
        let away = ShelfPlaylist(id: "list_x", name: "Away", pieces: ["p_online", "p_b"])
        guard case .choice(let choice) = stack.offer(away) else { return XCTFail("no choice") }
        XCTAssertEqual(choice.adds, 1)
        toStack.join(with: away)
        XCTAssertEqual(told.map { PolkaLibraryNotice($0, UIText.of("en")).told.words }, ["Added to the stack: 1 piece"])
    }

    func testThePiecesTickedGoAsTheListShowsThem() async throws {
        browser.showPlaylist("Concert")
        try await until("the playlist") { listed == "CA" }
        browser.choose(true)
        for piece in ["A", "C"] { browser.tick(entry(piece)) }
        XCTAssertEqual(browser.chosenInOrder.map(\.title), ["Canon", "Aria"])
    }

    /// E-title-2: a stack replaced or joined at a playlist, where no list of it is open, has «Очистить» when one opens, under a title
    /// or in the library; a stack cleared can still be brought back there.
    func testAListOfTheStackOpenedLaterOffersOnlyTheWayBackOfAClearing() async throws {
        let checks = PdfChecks(library: library), facts = PolkaLibraryFacts(language: "en")
        let list = PolkaStackList(stack: stack, facts: facts, another: PolkaAnotherPiece(library: library), close: {})
        let section = PolkaLibraryStackSection(stack: stack, to: toStack, compact: true, edge: 0, foot: 0, open: nil, act: { _ in }, more: { _ in [] })
            .environmentObject(facts)
            .environmentObject(checks)
            .environmentObject(PdfNotesReadings(library: library, checks: checks))
        for view in [AnyView(list), AnyView(section)] {
            stack.put([entry("D")])
            XCTAssertNotEqual(stack.join(with: concert), .unchanged)
            XCTAssertNotNil(stack.back)
            let replaced = try await back(under: view)
            XCTAssertNil(replaced)
            stack.clear()
            let cleared = try await back(under: view)
            XCTAssertEqual(cleared?.cleared, true)
        }
    }

    /// Canvas SP-02: whatever moves between the stack and «Недавние», the popover round the list is as high as all it holds: the search
    /// does not go under its edge with the last of the other pieces.
    func testThePopoverOfTheListIsAsHighAsWhatItHolds() async throws {
        let list = PolkaStackList(stack: stack, facts: PolkaLibraryFacts(language: "en"), another: PolkaAnotherPiece(library: library), close: {})
        let window = try await shown(AnyView(Color.clear.frame(width: 100, height: 44).polkaPopover(isPresented: .constant(true)) { list }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).polkaPopoverHost()))
        defer { window.isHidden = true }
        let popover = try XCTUnwrap(Self.scroll(in: window))
        let changes: [(String, () -> Void)] = [("some", { self.stack.put(["A", "B", "C"].map(self.entry)) }), ("all", { self.stack.put([self.entry("D")]) }),
                                               ("one off", { self.stack.remove([self.entry("A")]) }), ("none", { self.stack.clear() })]
        for (what, change) in changes {
            change()
            try await Task.sleep(for: .seconds(2 * PolkaMotion.stack))
            XCTAssertGreaterThan(popover.bounds.height, PolkaStackMeasure.row, what)
            XCTAssertEqual(popover.contentSize.height, popover.bounds.height, accuracy: 1, what)
        }
    }

    /// The step that can be taken back while the view stands on the screen: what it does as it goes is another rule.
    private func back(under view: AnyView) async throws -> StackStep? {
        let window = try await shown(view)
        defer { window.isHidden = true }
        return stack.back
    }

    private func shown(_ view: AnyView) async throws -> UIWindow {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 600, height: 800)
        let account = Account(options: nil, defaults: try XCTUnwrap(UserDefaults(suiteName: "PolkaLibraryStackTests.account")))
        let sync = LibrarySync(copyTitle: { _ in "" })
        window.rootViewController = UIHostingController(rootView: view.environmentObject(account).environmentObject(sync))
        window.isHidden = false
        try await Task.sleep(for: .milliseconds(300))
        return window
    }

    /// The outermost scroll view.
    private static func scroll(in view: UIView) -> UIScrollView? {
        view as? UIScrollView ?? view.subviews.lazy.compactMap { scroll(in: $0) }.first
    }

    // MARK: - The words of the choice

    func testTheChoiceSaysBeforeTheTouchWhatWillBe() {
        let text = UIText.of("ru")
        func choice(kept: String? = nil, adds: Int, already: Int) -> StackChoice {
            StackChoice(count: 5, kept: kept, name: "Стопка 30 декабря", adds: adds, already: already)
        }
        XCTAssertEqual(PolkaLibraryStackChoice.replaced(choice(adds: 2, already: 4), text), "Нынешняя, 5 пьес, сохранится плейлистом «Стопка 30 декабря»")
        XCTAssertEqual(PolkaLibraryStackChoice.replaced(choice(kept: "Зима", adds: 2, already: 4), text), "Нынешняя, 5 пьес, уже есть в плейлисте «Зима»")
        XCTAssertEqual(PolkaLibraryStackChoice.joined(choice(adds: 2, already: 4), text), "Добавятся 2 пьесы, ещё 4 уже в стопке")
        XCTAssertEqual(PolkaLibraryStackChoice.joined(choice(adds: 1, already: 0), text), "Добавится 1 пьеса")
        XCTAssertEqual(PolkaLibraryStackChoice.joined(choice(adds: 0, already: 6), text), "Все пьесы плейлиста уже в стопке")
    }

    // MARK: - The room

    /// The sign takes its zone and not the row's height; the button at a playlist and its choice stay in their room.
    func testTheRowAndTheButtonKeepTheirRoom() throws {
        let checks = PdfChecks(library: library)
        func row(sign: Bool) -> some View {
            PolkaLibraryRow(entry: entry("A"), compact: true, place: PolkaLibraryRowPlace(), sign: sign ? toStack.sign(of: entry("A")) : nil,
                            text: UIText.of("ru"), act: {}, more: [])
                .environmentObject(PolkaLibraryFacts(language: "ru"))
                .environmentObject(checks)
                .environmentObject(PdfNotesReadings(library: library, checks: checks))
        }
        for size in [DynamicTypeSize.large, .accessibility3] {
            XCTAssertEqual(OfferedSize.of(row(sign: true), width: 700, at: size).height, OfferedSize.of(row(sign: false), width: 700, at: size).height, accuracy: 1)
        }
        XCTAssertTrue(PolkaLibraryTop.standsUnder(narrow: true, stacked: true, .large), "a third of the screen: the title has its line")
        XCTAssertTrue(PolkaLibraryTop.standsUnder(narrow: false, stacked: true, .large), "a low window 700 wide with the column")
        XCTAssertFalse(PolkaLibraryTop.standsUnder(narrow: true, stacked: false, .large))
        XCTAssertFalse(PolkaLibraryTop.standsUnder(narrow: false, stacked: false, .xxxLarge))
        XCTAssertTrue(PolkaLibraryTop.standsUnder(narrow: true, stacked: false, .xxLarge))
        stack.put([entry("B")])
        browser.showPlaylist("Concert")
        for (width, wide, narrow) in [(842.0, true, false), (712, false, false), (558, false, true), (343, false, true), (288, false, true)] {
            for size in [DynamicTypeSize.large, .accessibility3] {
                let top = PolkaLibraryTop(library: library, browser: browser, wide: wide, narrow: narrow, title: "Концерт 22 марта", count: 2, text: UIText.of("ru"),
                                          sections: {}, add: {}, ask: { _ in }, toStack: toStack)
                XCTAssertLessThanOrEqual(OfferedSize.of(top, width: width, at: size).width, width + 1, "\(width) at \(size)")
                let choice = PolkaLibraryStackChoice(stack: stack, to: toStack, playlist: concert, stacked: narrow || size.isAccessibilitySize) {}
                XCTAssertLessThanOrEqual(OfferedSize.of(choice, width: width, at: size).width, width + 1, "\(width) at \(size)")
            }
        }
    }
}
