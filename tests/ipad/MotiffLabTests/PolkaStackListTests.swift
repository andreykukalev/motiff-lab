import SwiftUI
import XCTest

@testable import MotiffLab

/// The list under a piece's title (instruction of 30 December, part 11; canvas SP-01, SP-02): which rows stand where while it is
/// open, what the search finds first, and the title's button.
@MainActor
final class PolkaStackListTests: XCTestCase {
    private func piece(_ title: String, _ composer: String? = nil, tags: [String] = []) -> LibraryEntry {
        LibraryEntry(url: URL(fileURLWithPath: "/library/\(title).motiff.json"), project: "p_" + title, title: title, composer: composer, tags: tags,
                     modified: Date(timeIntervalSinceReferenceDate: 0))
    }

    private func pieces(_ titles: String) -> [LibraryEntry] { titles.map { piece(String($0)) } }

    private func shown(_ list: PolkaStackShown) -> String { list.rows.map(\.title).joined() }

    // MARK: - The rows

    func testAPieceTakenOffStaysWhereItWas() {
        var list = PolkaStackShown(stack: pieces("ABCD"))
        list.follow(pieces("ACD"))
        XCTAssertEqual(shown(list), "ABCD")
        list.follow(pieces("CD"))
        XCTAssertEqual(shown(list), "ABCD", "the first and the one after it")
        XCTAssertEqual(list.order, ["p_A", "p_B", "p_C", "p_D"], "what a second touch puts it back by")
        list.follow(pieces("BCDE"))
        XCTAssertEqual(shown(list), "ABCDE", "a new one stands at the end")
        list.follow([])
        XCTAssertEqual(shown(list), "ABCDE", "«Убрать все» leaves the rows")
    }

    func testAnAddedPieceTakenBackLeavesNoRow() {
        var list = PolkaStackShown(stack: pieces("AB"))
        list.follow(pieces("ABC"))
        list.drop(piece("C"))
        list.follow(pieces("AB"))
        XCTAssertEqual(shown(list), "AB")
    }

    func testAGripPutsARowAmongThoseTakenOffToo() {
        var list = PolkaStackShown(stack: pieces("ABCD"))
        list.follow(pieces("ACD"))
        let a = piece("A")
        list.arrange(["B", "C", "A", "D"].map { piece($0).url })
        XCTAssertEqual(list.next(after: a.url) { $0.title != "B" }?.title, "D")
        list.follow(pieces("CAD"))
        XCTAssertEqual(shown(list), "BCAD")
        XCTAssertNil(list.next(after: piece("D").url) { _ in true })
        list.follow(pieces("ACD"))
        XCTAssertEqual(shown(list).filter { $0 != "B" }, "ACD", "not written, the rows are the stack's again")
    }

    func testAPieceDeletedLeavesNoRowThoughItWasTakenOff() {
        var list = PolkaStackShown(stack: pieces("ABC"))
        list.follow(pieces("AC"))
        list.match(pieces("DCA"))
        XCTAssertEqual(shown(list), "AC")
    }

    func testRecentIsAFewPiecesNeitherOnTheStackNorOpen() {
        let list = PolkaStackShown(stack: pieces("AB"), recent: pieces("CADEFGH"), open: piece("C").url)
        XCTAssertEqual(list.recent.map(\.title), ["D", "E", "F", "G"])
    }

    // MARK: - The search

    private func found(_ typed: String) -> [String] {
        let library = [piece("Вальс ля минор", "Фредерик Шопен"), piece("Полонез", "Михаил Огинский"), piece("Лёгкая полька"), piece("Маленький вальс"),
                       piece("Ария", "Полина Виардо"), piece("Прощание", tags: ["вальс"]), piece("Für Elise", "Ludwig van Beethoven")]
        return LibrarySearch.find(typed, in: library, onStack: { _ in false }, locale: Locale(identifier: "ru")).map(\.title)
    }

    func testTitlesThatBeginWithWhatIsTypedComeFirst() {
        XCTAssertEqual(found("по"), ["Полонез", "Лёгкая полька", "Ария"], "the title, a word in it, the composer")
        XCTAssertEqual(found("вальс"), ["Вальс ля минор", "Маленький вальс", "Прощание"], "a tag last")
        XCTAssertEqual(found("ЛЕГ"), ["Лёгкая полька"], "letter case and «ё» aside")
        XCTAssertEqual(found("fur"), ["Für Elise"], "accents aside")
        XCTAssertEqual(found("вальс шопен"), ["Вальс ля минор"], "every word, in any field")
        XCTAssertEqual(found("  "), [])
        XCTAssertEqual(found("рондо"), [])
    }

    func testAmongEqualsThePiecesOfTheStackGoFirst() {
        let library = ["Полонез", "Полька", "Поле", "Лёгкая полька"].map { piece($0) }
        let found = LibrarySearch.find("пол", in: library, onStack: { ["Полька", "Лёгкая полька"].contains($0.title) }, locale: Locale(identifier: "ru"))
        XCTAssertEqual(found.map(\.title), ["Полька", "Поле", "Полонез", "Лёгкая полька"], "where the word stands goes before the stack")
    }

    // MARK: - The title

    /// The arrow stands after a title in the middle, which stays where it was; a composer or not, the button is a finger high.
    func testTheTitleKeepsItsPlaceBesideTheArrow() {
        let list = PolkaPieceList(text: .of("ru")) { _ in AnyView(EmptyView()) }
        func size<Under: View>(centred: Bool, narrow: Bool = false, under: Under = EmptyView()) -> CGSize {
            OfferedSize.of(PolkaTitleButton(list: list, spoken: "К Элизе", centred: centred, narrow: narrow, gap: 0) {
                Text("К Элизе").polkaText(PolkaType.titlePage)
            } under: { under }, width: nil)
        }
        let arrow = PolkaBarMeasure.titleArrow + PolkaSpace.xs
        XCTAssertEqual(size(centred: true).width - size(centred: false).width, arrow, accuracy: 1, "as much before it as after it")
        XCTAssertGreaterThanOrEqual(size(centred: true).height, PolkaSize.control)
        let plate = Color.clear.frame(width: 300, height: 1)
        XCTAssertEqual(size(centred: true, narrow: true, under: plate).width, 300 + 2 * PolkaSpace.sm, accuracy: 1,
                       "in a narrow bar the state under the title gives nothing to the arrow")
        let bar = PolkaPieceTopBar(title: "К Элизе", composer: "Людвиг ван Бетховен", way: .library(PolkaAction(title: "") {})) { EmptyView() }
        XCTAssertEqual(OfferedSize.of(bar.environment(\.polkaPieceList, list), width: 1194).height, PolkaSize.topbar, accuracy: 1)
    }
}

/// Which piece the list is about, over a real library.
@MainActor
final class PolkaAnotherPieceTests: OwnLibraryTestCase {
    func testAPieceWhosePdfIsAwayIsTheOneOnTheScreenWhileAnotherSounds() async throws {
        for name in ["A", "B"] { try KitPiece.file(name, id: "p_" + name.lowercased(), in: folder) }
        await library.reload()
        let sounding = try XCTUnwrap(library.entries.first { $0.title == "A" }), away = try XCTUnwrap(library.entries.first { $0.title == "B" })
        let another = PolkaAnotherPiece(library: library)
        XCTAssertNil(another.open)
        await another.openFile(sounding.url, sounding.title)
        XCTAssertEqual(another.open?.url, sounding.url)
        library.away = AwayPrompt(url: away.url, summary: try XCTUnwrap(library.summaries[away.url]), title: away.title, reason: .elsewhere)
        XCTAssertEqual(another.open?.url, away.url)
        await another.openFile(sounding.url, sounding.title)
        XCTAssertNil(library.away)
        await library.closeOpen()
    }
}
