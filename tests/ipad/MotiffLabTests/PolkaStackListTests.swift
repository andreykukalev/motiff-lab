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

    // MARK: - The rows

    /// behavior.md, part 11: a piece stands in one place, on the stack or in «Недавние», which is every other piece, the open one first.
    func testRecentIsEveryPieceThatIsNotOnTheStack() {
        let entries = Array("ABCDEFGHIJ").enumerated().map { at, title in
            LibraryEntry(url: piece(String(title)).url, title: String(title), composer: nil, tags: [], modified: Date(timeIntervalSinceReferenceDate: Double(at)))
        }
        func others(stack: String, open: String?) -> String {
            PolkaStackList.others(entries, stack: pieces(stack), open: open.map { piece($0).url }).map(\.title).joined()
        }
        XCTAssertEqual(others(stack: "", open: nil), "JIHGFEDCBA", "the one opened last first")
        XCTAssertEqual(others(stack: "", open: "C"), "CJIHGFEDBA")
        XCTAssertEqual(others(stack: "CJ", open: "C"), "IHGFEDBA", "one put on the stack leaves it")
        XCTAssertEqual(others(stack: "J", open: "C"), "CIHGFEDBA", "one taken off is back")
    }

    /// Andrei, 2 January 2027: under the title stand the composer, the playlists and the tags, and not where the piece was left.
    func testARowSaysTheComposerThePlaylistsAndTheTags() {
        let full = LibraryEntry(url: piece("A").url, title: "A", composer: "Фредерик Шопен", tags: ["вальс", "медленно"], playlists: ["Концерт"], modified: Date())
        XCTAssertEqual(full.belongs, ["Фредерик Шопен", "Концерт", "вальс", "медленно"])
        XCTAssertEqual(piece("A", tags: ["вальс"]).belongs, ["вальс"])
        XCTAssertEqual(piece("A", "").belongs, [], "nothing is said of what it has not")
    }

    /// Canvas SP-01, SP-06: the card is no higher than it needs nor than the canvas has it, and a row of the others stays in view.
    func testTheCardAndTheOthersShareTheRoom() {
        var room = PolkaStackRoom(fixed: 160, rows: 270, others: 2000)
        XCTAssertEqual(room.card(in: 692), 270)
        XCTAssertEqual(room.list(in: 692), 262)
        XCTAssertEqual(room.list(in: nil), 2000)
        room.rows = 1080
        XCTAssertEqual(room.card(in: 992), PolkaStackMeasure.card)
        XCTAssertEqual(room.card(in: 392), 178, "over the keyboard")
        XCTAssertEqual(room.list(in: 392), PolkaStackMeasure.row)
        XCTAssertEqual(room.card(in: 92), PolkaStackMeasure.row, "never nothing")
        room.others = 108
        XCTAssertEqual(room.list(in: 992), 108)
        XCTAssertEqual(PolkaStackRoom(fixed: 100, others: 2000).list(in: 392), 292, "an empty stack leaves them the whole room")
    }

    /// Andrei, 2 January 2027: the stack stays in view while something is typed, and what is found has half of the room under it.
    func testTheStackStaysOverWhatASearchFound() {
        var room = PolkaStackRoom(fixed: 200, rows: 270, others: 2000, searches: true)
        XCTAssertEqual(room.card(in: 400), 100, "over the keyboard")
        XCTAssertEqual(room.list(in: 400), 100)
        XCTAssertEqual(room.card(in: 900), 270)
        XCTAssertEqual(room.list(in: 900), 430)
        room.others = PolkaStackMeasure.row
        XCTAssertEqual(room.card(in: 400), 200 - PolkaStackMeasure.row, "one piece found takes its own row alone")
        XCTAssertEqual(room.card(in: nil), 270)
    }

    /// Canvas SP-02: the piece flies from its row to the one it has now, and a row on its way out does not call it back.
    func testAPieceFliesToItsNewRow() {
        let flight = PolkaStackFlight(), flown = piece("A"), other = piece("B")
        let below = CGRect(x: 0, y: 500, width: 500, height: 54), above = CGRect(x: 0, y: 100, width: 500, height: 54)
        flight.begin(flown, toStack: true)
        XCTAssertNil(flight.way, "a row never seen")
        flight.stands(flown, onStack: false, at: below)
        flight.begin(flown, toStack: true)
        XCTAssertEqual(flight.way?.place, below)
        flight.stands(other, onStack: true, at: above)
        flight.stands(flown, onStack: false, at: above)
        XCTAssertEqual(flight.way?.place, below)
        flight.stands(flown, onStack: true, at: above)
        XCTAssertEqual(flight.way?.place, above)
        XCTAssertTrue(flight.carries(flown))
        XCTAssertFalse(flight.carries(other))
        flight.end()
        XCTAssertFalse(flight.carries(flown))
    }

    /// A row of «Недавние» out of sight calls no piece, one that stands there too: it flies to the edge it is past.
    func testAPieceFliesToTheEdgeItsRowIsPast() {
        let flight = PolkaStackFlight(), flown = piece("A")
        flight.stands(flown, onStack: true, at: CGRect(x: 0, y: 100, width: 500, height: 54))
        flight.window = CGRect(x: 0, y: 400, width: 500, height: 200)
        flight.others = CGRect(x: 0, y: -600, width: 500, height: 5400)
        for (share, y) in [(0.9, 546), (0, 400), (0.2, 480)] as [(CGFloat, CGFloat)] {
            flight.begin(flown, toStack: false)
            flight.leaves(to: share)
            XCTAssertEqual(flight.way?.place.minY, 100, "drawn first where it stood")
            flight.takesOff()
            let end = CGRect(x: 0, y: y, width: 500, height: 54)
            XCTAssertEqual(flight.way?.place, end)
            for past in [340, 610] as [CGFloat] {
                flight.stands(flown, onStack: false, at: CGRect(x: 0, y: past, width: 500, height: 54))
                XCTAssertEqual(flight.way?.place, end, "a row at \(past) is out of sight")
            }
            flight.end()
            flight.stands(flown, onStack: true, at: CGRect(x: 0, y: 100, width: 500, height: 54))
        }
        flight.begin(flown, toStack: false)
        flight.leaves(to: 0.2)
        flight.takesOff()
        let row = CGRect(x: 0, y: 490, width: 500, height: 54)
        flight.stands(flown, onStack: false, at: row)
        flight.others.origin.y = -700
        XCTAssertEqual(flight.way?.place, row, "its own row knows better")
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
